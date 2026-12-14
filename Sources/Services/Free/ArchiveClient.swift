import Foundation

/// Internet Archive：公共领域音频 / Live Music Archive，无需 key
final class ArchiveClient {
    static let shared = ArchiveClient()

    func search(_ query: String) async throws -> [Track] {
        var comp = URLComponents(string: "https://archive.org/advancedsearch.php")
        comp?.queryItems = [
            .init(name: "q", value: "mediatype:(audio) AND (\(query))"),
            .init(name: "fl[]", value: "identifier"),
            .init(name: "fl[]", value: "title"),
            .init(name: "fl[]", value: "creator"),
            .init(name: "rows", value: "25"),
            .init(name: "page", value: "1"),
            .init(name: "output", value: "json"),
        ]
        guard let url = comp?.url else { throw AppError("Archive 地址异常") }
        let (data, _) = try await URLSession.shared.data(from: url)

        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let response = root["response"] as? [String: Any],
              let docs = response["docs"] as? [[String: Any]] else {
            throw AppError("Archive 返回结构异常")
        }

        return docs.compactMap { doc in
            guard let identifier = doc["identifier"] as? String else { return nil }
            let title = (doc["title"] as? String) ?? identifier
            var creator = "Internet Archive"
            if let c = doc["creator"] as? String {
                creator = c
            } else if let arr = doc["creator"] as? [String], let first = arr.first {
                creator = first
            }
            return Track(
                id: "archive:" + identifier,
                source: .archive,
                title: title,
                artist: creator,
                archiveID: identifier
            )
        }
    }

    /// 惰性解析：取 metadata 里第一个可播放音频文件
    func audioURL(for track: Track) async throws -> URL {
        guard let identifier = track.archiveID else {
            if let u = track.streamURL { return u }
            throw AppError("缺少 Archive 标识")
        }
        guard let metaURL = URL(string: "https://archive.org/metadata/\(identifier)") else {
            throw AppError("Archive metadata 地址异常")
        }
        let (data, _) = try await URLSession.shared.data(from: metaURL)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let files = root["files"] as? [[String: Any]] else {
            throw AppError("Archive metadata 解析失败")
        }

        let candidates = files.compactMap { f -> String? in
            guard let name = f["name"] as? String else { return nil }
            let lower = name.lowercased()
            guard lower.hasSuffix(".mp3") || lower.hasSuffix(".m4a") || lower.hasSuffix(".ogg") || lower.hasSuffix(".flac") else { return nil }
            return name
        }
        guard let name = candidates.first else { throw AppError("该 Archive 条目没有可直接播放的音频文件") }
        let escaped = name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? name
        guard let url = URL(string: "https://archive.org/download/\(identifier)/\(escaped)") else {
            throw AppError("Archive 音频地址异常")
        }
        return url
    }
}
