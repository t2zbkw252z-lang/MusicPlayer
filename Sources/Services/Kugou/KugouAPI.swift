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
        // 优先高音质 hash
        let hash = (item["SQFileHash"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            ?? (item["HQFileHash"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            ?? (item["FileHash"] as? String)
        guard let hash, !hash.isEmpty else { return nil }
        let name = clean((item["SongName"] as? String) ?? "未知歌曲")
        let singer = clean((item["SingerName"] as? String) ?? "未知歌手")
        let album = item["AlbumName"] as? String
        let duration = (item["Duration"] as? Int) ?? 0
        let albumID = (item["AlbumID"] as? String) ?? (item["AlbumID"] as? Int).map(String.init)
        var artwork: URL?
        if let img = item["Image"] as? String, !img.isEmpty {
            artwork = URL(string: img.replacingOccurrences(of: "{size}", with: "400"))
        }
        return Track(
            id: "kugou:\(hash)", source: .kugou, title: name, artist: singer,
            album: album, duration: duration > 0 ? Double(duration) : nil,
            artworkURL: artwork, kugouHash: hash, kugouAlbumID: albumID
        )
    }

    private static func clean(_ s: String) -> String {
        s.replacingOccurrences(of: "<em>", with: "")
            .replacingOccurrences(of: "</em>", with: "")
    }

    /// 播放地址：移动接口优先，PC 接口兜底
    func playURL(hash: String, albumID: String?) async throws -> URL {
        // 1. m.kugou.com getSongInfo
        let resp = try await HTTPClient.shared.request(
            "https://m.kugou.com/app/i/getSongInfo.php",
            params: ["cmd": "playInfo", "hash": hash],
            headers: ["User-Agent": Self.ua, "Referer": "https://m.kugou.com/"],
            cookie: AppConfig.kugouCookie.isEmpty ? nil : AppConfig.kugouCookie
        )
        if let root = try? JSONSerialization.jsonObject(with: resp.data) as? [String: Any] {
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
        throw AppError("酷狗拿不到播放地址（VIP 歌需在设置里登录酷狗）")
    }
}
