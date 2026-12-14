import Foundation
import CommonCrypto

/// 酷狗音乐网页/移动接口（匿名可搜可播免费歌，VIP 需登录 cookie）
final class KugouAPI {
    static let shared = KugouAPI()
    private init() {}

    private static let ua = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    static func md5(_ s: String) -> String {
        var digest = [UInt8](repeating: 0, count: Int(CC_MD5_DIGEST_LENGTH))
        _ = s.withCString { CC_MD5($0, CC_LONG(strlen($0)), &digest) }
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// complexsearch：不受地区过滤，带 web 签名
    func search(_ keyword: String, limit: Int = 30) async throws -> [Track] {
        let mid = Self.md5(UUID().uuidString)
        let dfid = String(mid.prefix(24))
        var params: [String: String] = [
            "srcappid": "2919", "clientver": "1000",
            "clienttime": String(Int(Date().timeIntervalSince1970 * 1000)),
            "mid": mid, "uuid": mid, "dfid": dfid,
            "keyword": keyword, "page": "1", "pagesize": String(limit),
            "bitrate": "0", "isfuzzy": "0", "inputtype": "0",
            "platform": "WebFilter", "userid": "0",
            "iscorrection": "1", "privilege_filter": "0", "filter": "10",
            "token": "", "appid": "1014",
        ]
        if let token = AppConfig.cookieValue("token", in: AppConfig.kugouCookie) {
            params["token"] = token
        }
        if let userid = AppConfig.cookieValue("userid", in: AppConfig.kugouCookie) {
            params["userid"] = userid
        }
        let salt = "NVPh5oo715z5DIWAeQlhMDsWXXQV4hwt"
        let joined = params.map { "\($0.key)=\($0.value)" }.sorted().joined()
        params["signature"] = Self.md5(salt + joined + salt)
        var cookie = "kg_mid=\(mid); kg_dfid=\(dfid)"
        if !AppConfig.kugouCookie.isEmpty { cookie += "; " + AppConfig.kugouCookie }
        let resp = try await HTTPClient.shared.request(
            "https://complexsearch.kugou.com/v2/search/song",
            params: params,
            headers: ["User-Agent": Self.ua, "Referer": "https://www.kugou.com/"],
            cookie: cookie
        )
        guard let root = try? JSONSerialization.jsonObject(with: resp.data) as? [String: Any],
              let data = root["data"] as? [String: Any],
              let lists = data["lists"] as? [[String: Any]] else {
            throw AppError("酷狗搜索响应异常（HTTP \(resp.status)）")
        }
        return lists.compactMap { Self.track(from: $0) }
    }

    static func track(from item: [String: Any]) -> Track? {
        // 未登录优先普通 hash（更可能免费可播），高音质 hash 做降级备选；
        // 已登录则优先高音质。备选 hash 存在 alternates，取址失败自动降档。
        let hashes = orderedHashes(
            high: [item["SQFileHash"], item["HQFileHash"]],
            standard: item["FileHash"]
        )
        guard let hash = hashes.first else { return nil }
        let name = clean((item["SongName"] as? String) ?? "未知歌曲")
        let singer = clean((item["SingerName"] as? String) ?? "未知歌手")
        let album = item["AlbumName"] as? String
        let duration = (item["Duration"] as? Int) ?? 0
        let albumID = (item["AlbumID"] as? String) ?? (item["AlbumID"] as? Int).map(String.init)
        var artwork: URL?
        if let img = item["Image"] as? String, !img.isEmpty {
            artwork = URL(string: img.replacingOccurrences(of: "{size}", with: "400"))
        }
        var track = Track(
            id: "kugou:\(hash)", source: .kugou, title: name, artist: singer,
            album: album, duration: duration > 0 ? Double(duration) : nil,
            artworkURL: artwork, kugouHash: hash, kugouAlbumID: albumID
        )
        track.alternates = hashAlternates(of: track, hashes: hashes)
        return track
    }

    private static func orderedHashes(high: [Any?], standard: Any?) -> [String] {
        let highHashes = high.compactMap { value -> String? in
            guard let hash = value as? String, !hash.isEmpty else { return nil }
            return hash
        }
        let standardHash = (standard as? String).flatMap { $0.isEmpty ? nil : $0 }
        let ordered = AppConfig.kugouLoggedIn
            ? highHashes + [standardHash].compactMap { $0 }
            : [standardHash].compactMap { $0 } + highHashes
        var seen: Set<String> = []
        return ordered.filter { seen.insert($0).inserted }
    }

    private static func hashAlternates(of track: Track, hashes: [String]) -> [Track]? {
        let alternates = hashes.dropFirst().map { hash in
            var alternate = track
            alternate.id = "kugou:\(hash)"
            alternate.kugouHash = hash
            alternate.alternates = nil
            return alternate
        }
        return alternates.isEmpty ? nil : alternates
    }

    private static func clean(_ s: String) -> String {
        s.replacingOccurrences(of: "<em>", with: "")
            .replacingOccurrences(of: "</em>", with: "")
    }

    /// 播放地址：移动接口 getSongInfo；试听片段不算可播。
    func playURL(
        hash: String,
        albumID: String?,
        expectedDuration: TimeInterval? = nil
    ) async throws -> URL {
        // 1. m.kugou.com getSongInfo
        let resp = try await HTTPClient.shared.request(
            "https://m.kugou.com/app/i/getSongInfo.php",
            params: ["cmd": "playInfo", "hash": hash],
            headers: ["User-Agent": Self.ua, "Referer": "https://m.kugou.com/"],
            cookie: AppConfig.kugouCookie.isEmpty ? nil : AppConfig.kugouCookie
        )
        if let root = try? JSONSerialization.jsonObject(with: resp.data) as? [String: Any],
           Self.isFullTrack(root, expectedDuration: expectedDuration) {
            if let s = root["url"] as? String, !s.isEmpty, let url = URL(string: s) {
                return url
            }
            if let arr = root["backup_url"] as? [String],
               let s = arr.first, !s.isEmpty, let url = URL(string: s) {
                return url
            }
            if let s = root["backup_url"] as? String, !s.isEmpty, let url = URL(string: s) {
                return url
            }
        }
        throw AppError("酷狗拿不到完整播放地址")
    }

    /// 返回时长明显短于原曲时多半是试听片段，交给上层换 hash/换源。
    private static func isFullTrack(
        _ root: [String: Any],
        expectedDuration: TimeInterval?
    ) -> Bool {
        guard let expectedDuration, expectedDuration > 60,
              let returnedDuration = (root["timeLength"] as? NSNumber)?.doubleValue,
              returnedDuration > 0 else {
            return true
        }
        return returnedDuration >= expectedDuration * 0.8
    }

    // MARK: - 榜单（免登录，已实测）

    /// 排行榜：8888 = 酷狗 TOP500，6666 = 飙升榜，23784 = 网络红歌榜
    func chart(rankID: Int = 8888, limit: Int = 30) async throws -> [Track] {
        let resp = try await HTTPClient.shared.request(
            "http://mobilecdn.kugou.com/api/v3/rank/song",
            params: [
                "version": "9108", "ranktype": "1", "plat": "0",
                "pagesize": String(limit), "rankid": String(rankID), "page": "1",
            ],
            headers: ["User-Agent": Self.ua]
        )
        guard let root = try? JSONSerialization.jsonObject(with: resp.data) as? [String: Any],
              let data = root["data"] as? [String: Any],
              let info = data["info"] as? [[String: Any]], !info.isEmpty else {
            throw AppError("酷狗榜单响应异常（HTTP \(resp.status)）")
        }
        return info.compactMap { Self.chartTrack(from: $0) }
    }

    static func chartTrack(from item: [String: Any]) -> Track? {
        // 首页免登录优先普通 hash（更可能免费可播），320/SQ 做降级备选；
        // 已登录则优先高音质 hash。
        let hashes = orderedHashes(
            high: [item["sqhash"], item["320hash"]],
            standard: item["hash"]
        )
        guard let hash = hashes.first else { return nil }
        let name = clean((item["songname"] as? String) ?? "未知歌曲")
        var singer = "未知歌手"
        if let authors = item["authors"] as? [[String: Any]] {
            let names = authors.compactMap { $0["author_name"] as? String }.filter { !$0.isEmpty }
            if !names.isEmpty { singer = names.joined(separator: " / ") }
        }
        let duration = (item["duration"] as? Int) ?? 0
        let albumID = (item["album_id"] as? String) ?? (item["album_id"] as? Int).map(String.init)
        var artwork: URL?
        if let cover = item["album_sizable_cover"] as? String, !cover.isEmpty {
            artwork = URL(string: cover.replacingOccurrences(of: "{size}", with: "400"))
        }
        var track = Track(
            id: "kugou:\(hash)", source: .kugou, title: name, artist: singer,
            duration: duration > 0 ? Double(duration) : nil,
            artworkURL: artwork, kugouHash: hash, kugouAlbumID: albumID
        )
        track.alternates = hashAlternates(of: track, hashes: hashes)
        return track
    }

    // MARK: - 歌词（免登录，已实测：search 拿 id+accesskey，download 拿 base64 LRC）

    func lyrics(hash: String, duration: TimeInterval?) async throws -> String {
        var params: [String: String] = [
            "ver": "1", "man": "yes", "client": "mobi",
            "keyword": "", "hash": hash,
        ]
        if let duration, duration > 0 {
            params["duration"] = String(Int(duration * 1000))
        }
        let searchResp = try await HTTPClient.shared.request(
            "http://lyrics.kugou.com/search",
            params: params,
            headers: ["User-Agent": Self.ua]
        )
        guard let root = try? JSONSerialization.jsonObject(with: searchResp.data) as? [String: Any],
              let candidates = root["candidates"] as? [[String: Any]],
              let first = candidates.first,
              let id = (first["id"] as? String) ?? (first["id"] as? Int).map(String.init),
              let accesskey = first["accesskey"] as? String else {
            throw AppError("酷狗没有这首歌的歌词")
        }
        let dlResp = try await HTTPClient.shared.request(
            "http://lyrics.kugou.com/download",
            params: [
                "ver": "1", "client": "pc", "id": id,
                "accesskey": accesskey, "fmt": "lrc", "charset": "utf8",
            ],
            headers: ["User-Agent": Self.ua]
        )
        guard let dl = try? JSONSerialization.jsonObject(with: dlResp.data) as? [String: Any],
              let content = dl["content"] as? String,
              let data = Data(base64Encoded: content),
              let text = String(data: data, encoding: .utf8) else {
            throw AppError("酷狗歌词下载失败")
        }
        return text
    }
}
