import AVFoundation

/// 给 AVPlayer 的请求注入 Referer / UA。
/// AVPlayer 不让你直接改 header，所以把 URL 换成自定义 scheme，再在 resource loader 里还原。
final class HeaderInjector: NSObject, AVAssetResourceLoaderDelegate {
    static let scheme = "dshmedia"

    private static var registry: [String: URL] = [:]
    private static let lock = NSLock()

    private let headers: [String: String]
    private let session: URLSession
    private var tasks: [ObjectIdentifier: URLSessionDataTask] = [:]

    init(headers: [String: String]) {
        self.headers = headers
        let cfg = URLSessionConfiguration.default
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 600
        session = URLSession(configuration: cfg)
        super.init()
    }

    static func wrap(_ url: URL) -> URL {
        guard var comp = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        comp.scheme = scheme
        guard let wrapped = comp.url else { return url }
        lock.lock()
        registry[wrapped.absoluteString] = url
        lock.unlock()
        return wrapped
    }

    static func original(for wrapped: URL) -> URL? {
        lock.lock()
        defer { lock.unlock() }
        return registry[wrapped.absoluteString]
    }

    private func applyHeaders(_ request: inout URLRequest) {
        for (k, v) in headers { request.setValue(v, forHTTPHeaderField: k) }
    }

    func resourceLoader(
        _ resourceLoader: AVAssetResourceLoader,
        shouldWaitForLoadingOfRequestedResource loadingRequest: AVAssetResourceLoadingRequest
    ) -> Bool {
        guard let wrapped = loadingRequest.request.url,
              let real = HeaderInjector.original(for: wrapped) else { return false }

        // 只问元信息（时长/类型）
        if let info = loadingRequest.contentInformationRequest,
           loadingRequest.dataRequest == nil {
            var head = URLRequest(url: real)
            head.httpMethod = "HEAD"
            applyHeaders(&head)
            session.dataTask(with: head) { _, response, _ in
                if let http = response as? HTTPURLResponse {
                    info.contentType = http.mimeType
                    info.isByteRangeAccessSupported = true
                    if let len = http.value(forHTTPHeaderField: "Content-Length"), let total = Int64(len) {
                        info.contentLength = total
                    }
                }
                loadingRequest.finishLoading()
            }.resume()
            return true
        }

        var req = URLRequest(url: real)
        applyHeaders(&req)

        if let dataReq = loadingRequest.dataRequest {
            let start = dataReq.currentOffset
            let suffix: String
            if dataReq.requestsAllDataToEndOfResource {
                suffix = ""
            } else {
                suffix = String(start + Int64(dataReq.requestedLength) - 1)
            }
            req.setValue("bytes=\(start)-\(suffix)", forHTTPHeaderField: "Range")
        }

        let task = session.dataTask(with: req) { [weak self] data, response, error in
            defer { self?.tasks[ObjectIdentifier(loadingRequest)] = nil }
            if let error {
                loadingRequest.finishLoading(with: error)
                return
            }
            if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
                loadingRequest.finishLoading(with: mediaError("媒体请求 HTTP \(http.statusCode)"))
                return
            }
            if let info = loadingRequest.contentInformationRequest, let http = response as? HTTPURLResponse {
                info.contentType = http.mimeType
                info.isByteRangeAccessSupported = true
                if let cr = http.value(forHTTPHeaderField: "Content-Range"),
                   let total = cr.split(separator: "/").last,
                   let bytes = Int64(total) {
                    info.contentLength = bytes
                } else if let len = http.value(forHTTPHeaderField: "Content-Length"), let bytes = Int64(len) {
                    info.contentLength = bytes
                }
            }
            if let data, !data.isEmpty {
                loadingRequest.dataRequest?.respond(with: data)
            }
            loadingRequest.finishLoading()
        }
        tasks[ObjectIdentifier(loadingRequest)] = task
        task.resume()
        return true
    }

    func resourceLoader(
        _ resourceLoader: AVAssetResourceLoader,
        didCancel loadingRequest: AVAssetResourceLoadingRequest
    ) {
        tasks[ObjectIdentifier(loadingRequest)]?.cancel()
        tasks[ObjectIdentifier(loadingRequest)] = nil
    }
}

/// AVPlayer 需要一个 NSError 类型
private func mediaError(_ message: String) -> NSError {
    NSError(domain: "MusicPlayer.Media", code: -1, userInfo: [NSLocalizedDescriptionKey: message])
}
