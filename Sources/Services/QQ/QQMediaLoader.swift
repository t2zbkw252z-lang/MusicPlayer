import Foundation

enum StreamSource: Sendable {
    case local(URL)
    case remote(URL, headers: [String: String])
}

/// QQ 音乐的播放取词：能直连的直连，加密音质走「整曲下载 → QMC2 解密 → 本地播放」
final class QQMediaLoader {
    static let shared = QQMediaLoader()

    private let fm = FileManager.default
    private let session: URLSession

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 600
        session = URLSession(configuration: cfg)
    }

    var cacheDir: URL {
        let base = fm.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("QQMedia", isDirectory: true)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    func cachedSize() -> Int64 {
        guard let items = try? fm.contentsOfDirectory(at: cacheDir, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        return items.reduce(Int64(0)) { acc, u in
            let size = (try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return acc + Int64(size)
        }
    }

    func clearCache() {
        guard let items = try? fm.contentsOfDirectory(at: cacheDir, includingPropertiesForKeys: nil) else { return }
        for u in items { try? fm.removeItem(at: u) }
    }

    func resolve(track: Track, quality: QQQuality) async throws -> StreamSource {
        guard let mid = track.qqSongMid else { throw AppError("缺少 songmid") }
        let mediaMid = track.qqMediaMid ?? mid

        // 音质降级链：选定的 → 320k → 128k
        var chain: [QQQuality] = [quality]
        if quality != .mp3_320 { chain.append(.mp3_320) }
        if !chain.contains(.mp3_128) { chain.append(.mp3_128) }

        var lastError: Error = AppError("拿不到播放地址")

        for q in chain {
            do {
                if let local = cached(mid: mid, quality: q) { return .local(local) }

                let media = try await QQMusicAPI.shared.media(mid: mid, mediaMid: mediaMid, quality: q)

                if QMCDecryptor.looksEncrypted(media.filename) || q.encrypted {
                    // 加密音质：完整下载后解密
                    let raw = try await download(media.url, headers: QQMusicAPI.playbackHeaders)
                    var ekey: String?
                    if QMCDecryptor.detectFooter([UInt8](raw)).ekey == nil {
                        ekey = try? await QQMusicAPI.shared.ekey(filename: media.filename, mid: mid, mediaMid: mediaMid)
                    }
                    let result = try QMCDecryptor.decrypt(raw, ekey: ekey, filename: media.filename)
                    let url = try store(result.data, mid: mid, quality: q, ext: result.ext)
                    return .local(url)
                }

                // 未加密的 mp3：直接流播，带上 Referer
                return .remote(media.url, headers: QQMusicAPI.playbackHeaders)
            } catch {
                lastError = error
                continue
            }
        }
        throw lastError
    }

    // MARK: - 缓存

    private func fileURL(mid: String, quality: QQQuality, ext: String) -> URL {
        cacheDir.appendingPathComponent("\(mid)_\(quality.rawValue).\(ext)")
    }

    private func cached(mid: String, quality: QQQuality) -> URL? {
        for ext in ["flac", "mp3", "ogg", "m4a"] {
            let u = fileURL(mid: mid, quality: quality, ext: ext)
            if fm.fileExists(atPath: u.path) { return u }
        }
        return nil
    }

    private func store(_ data: Data, mid: String, quality: QQQuality, ext: String) throws -> URL {
        let u = fileURL(mid: mid, quality: quality, ext: ext)
        try data.write(to: u, options: .atomic)
        return u
    }

    private func download(_ url: URL, headers: [String: String]) async throws -> Data {
        var req = URLRequest(url: url)
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, http.statusCode >= 400 {
            throw AppError("下载失败 HTTP \(http.statusCode)")
        }
        guard data.count > 1024 else { throw AppError("下载内容过短（\(data.count) 字节）") }
        return data
    }
}
