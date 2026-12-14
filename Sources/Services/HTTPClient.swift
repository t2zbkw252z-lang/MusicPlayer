import Foundation

/// 手动 cookie / 不跟随重定向的 HTTP 小工具（扫码登录流程用）
final class HTTPClient: NSObject, URLSessionTaskDelegate {
    struct Response {
        let data: Data
        let status: Int
        let headers: [String: String]
        var text: String { String(data: data, encoding: .utf8) ?? "" }
        /// Set-Cookie 里解析出的 name=value
        var cookies: [String: String] {
            var out: [String: String] = [:]
            for (k, v) in headers where k.lowercased() == "set-cookie" {
                for part in v.components(separatedBy: ", ") {
                    let first = part.split(separator: ";").first.map(String.init) ?? ""
                    let kv = first.split(separator: "=", maxSplits: 1)
                    if kv.count == 2 {
                        out[String(kv[0]).trimmingCharacters(in: .whitespaces)] = String(kv[1])
                    }
                }
            }
            return out
        }
    }

    static let shared = HTTPClient()
    private var session: URLSession!

    private override init() {
        super.init()
        let cfg = URLSessionConfiguration.ephemeral
        cfg.httpCookieStorage = nil
        cfg.httpShouldSetCookies = false
        cfg.timeoutIntervalForRequest = 20
        session = URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil) // 不自动跟随，登录流程要自己读 Location / Set-Cookie
    }

    func request(_ urlString: String,
                 method: String = "GET",
                 params: [String: String] = [:],
                 headers: [String: String] = [:],
                 form: [String: String]? = nil,
                 jsonBody: [String: Any]? = nil,
                 cookie: String? = nil) async throws -> Response {
        var comps = URLComponents(string: urlString)!
        if !params.isEmpty {
            comps.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        var req = URLRequest(url: comps.url!)
        req.httpMethod = method
        req.setValue(AppConfig.userAgent, forHTTPHeaderField: "User-Agent")
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        if let cookie, !cookie.isEmpty { req.setValue(cookie, forHTTPHeaderField: "Cookie") }
        if let form {
            req.httpBody = form.map { "\($0.key)=\(Self.formEscape($0.value))" }
                .joined(separator: "&").data(using: .utf8)
            req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        }
        if let jsonBody {
            req.httpBody = try JSONSerialization.data(withJSONObject: jsonBody)
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, resp) = try await session.data(for: req)
        let http = resp as? HTTPURLResponse
        var hdrs: [String: String] = [:]
        http?.allHeaderFields.forEach { hdrs[String(describing: $0.key)] = String(describing: $0.value) }
        return Response(data: data, status: http?.statusCode ?? 0, headers: hdrs)
    }

    static func formEscape(_ s: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    static func cookieHeader(_ dict: [String: String]) -> String {
        dict.map { "\($0.key)=\($0.value)" }.joined(separator: "; ")
    }
}
