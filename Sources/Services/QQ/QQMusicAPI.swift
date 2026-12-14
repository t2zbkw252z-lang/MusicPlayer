import Foundation

struct QQMedia {
    let url: URL
    let filename: String
}

/// QQ 音乐非官方接口（y.qq.com 网页端同一套 musicu.fcg）
/// 需要带会员 cookie：uin + qm_keyst（或 qqmusic_key）
final class QQMusicAPI {
    static let shared = QQMusicAPI()

    private let endpoint = URL(string: "https://u6.y.qq.com/cgi-bin/musicu.fcg")!
    private let session: URLSession

    static let playbackHeaders: [String: String] = [
        "Referer": "https://y.qq.com/",
        "Origin": "https://y.qq.com",
        "User-Agent": AppConfig.userAgent,
    ]

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 25
        cfg.timeoutIntervalForResource = 300
        cfg.httpAdditionalHeaders = QQMusicAPI.playbackHeaders
        session = URLSession(configuration: cfg)
    }

    // MARK: - 公共请求

    private func comm(needCookie: Bool) -> [String: Any] {
        ["cv": 4747474,
         "ct": 24,
         "format": "json",
         "inCharset": "utf-8",
         "outCharset": "utf-8",
         "notice": 0,
         "platform": "yqq.json",
         "needNewCode": 1,
         "uin": needCookie ? AppConfig.qqUIN : "0",
         "g_tk_new_20200303": 5381,
         "g_tk": 5381]
    }

    private func post(_ payload: [String: Any]) async throws -> [String: Any] {
        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("https://y.qq.com/", forHTTPHeaderField: "Referer")
        req.setValue(AppConfig.userAgent, forHTTPHeaderField: "User-Agent")
        let cookie = AppConfig.qqCookie.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cookie.isEmpty { req.setValue(cookie, forHTTPHeaderField: "Cookie") }
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await session.data(for: req)
        if let http = response as? HTTPURLResponse {
            if http.statusCode == 403 { throw AppError("Cookie 已失效（403），重新抓一次 qm_keyst") }
            if http.statusCode >= 400 { throw AppError("接口 HTTP \(http.statusCode)") }
        }
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw AppError("响应不是 JSON（\(data.count) 字节）")
        }
        if let code = root["code"] as? Int, code != 0 {
            throw AppError("接口返回 code=\(code)")
        }
        return root
    }

    private func module(_ root: [String: Any]) throws -> [String: Any] {
        guard let req = root["req_1"] as? [String: Any] else { throw AppError("缺少 req_1") }
        if let code = req["code"] as? Int, code != 0 {
            throw AppError("模块返回 code=\(code)")
        }
        guard let data = req["data"] as? [String: Any] else { throw AppError("缺少 data") }
        return data
    }

    // MARK: - 搜索

    func search(_ keyword: String, limit: Int = 30) async throws -> [Track] {
        let payload: [String: Any] = [
            "comm": comm(needCookie: false),
            "req_1": [
                "module": "music.search.SearchCgiService",
                "method": "DoSearchForQQMusicMobile",
                "param": [
                    "query": keyword,
                    "num_per_page": limit,
                    "page_num": 1,
                    "search_type": 0,
                    "searchid": "0",
                    "grp": 1,
                ],
            ],
        ]
        let data = try module(try await post(payload))
        var songs: [[String: Any]] = []
        if let body = data["body"] as? [String: Any],
           let song = body["song"] as? [String: Any],
           let list = song["list"] as? [[String: Any]] {
            songs = list
        } else if let list = data["song"] as? [String: Any], let items = list["list"] as? [[String: Any]] {
            songs = items
        }
        guard !songs.isEmpty else { throw AppError("没有搜到结果（cookie 有效时才有完整结果）") }
        return songs.compactMap { Self.track(from: $0) }
    }

    // MARK: - 歌单

    /// 从分享链接 / 纯数字 / "disstid=xxx" 里取出歌单 id
    static func playlistID(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        if trimmed.allSatisfy({ $0.isNumber }) { return trimmed }

        let patterns = ["disstid=(\\d+)", "id=(\\d+)", "playlist/(\\d+)"]
        for p in patterns {
            if let re = try? NSRegularExpression(pattern: p),
               let m = re.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
               m.numberOfRanges > 1,
               let r = Range(m.range(at: 1), in: trimmed) {
                return String(trimmed[r])
            }
        }
        return nil
    }

    func playlist(disstid: String) async throws -> [Track] {
        let payload: [String: Any] = [
            "comm": comm(needCookie: false),
            "req_1": [
                "module": "music.playlist.PlaylistInfoServer",
                "method": "GetPlaylistDetail",
                "param": [
                    "disstid": Int(disstid) ?? 0,
                    "dirid": 0,
                    "page_num": 1,
                    "num": 1000,
                    "song_begin": 0,
                    "onlysong": 0,
                    "format": "json",
                    "global_collection_id": "",
                ],
            ],
        ]
        let data = try module(try await post(payload))
        guard let cdlist = data["cdlist"] as? [[String: Any]],
              let first = cdlist.first,
              let songlist = first["songlist"] as? [[String: Any]] else {
            throw AppError("歌单解析失败（歌单可能被设为私密）")
        }
        return songlist.compactMap { Self.track(from: $0) }
    }

    struct PlaylistRef: Identifiable, Hashable {
        let id: String
        let name: String
    }

    /// 我收藏 / 创建的歌单（需要 cookie）
    func myPlaylists(uin: String) async throws -> [PlaylistRef] {
        let payload: [String: Any] = [
            "comm": comm(needCookie: true),
            "req_1": [
                "module": "music.musichallSongListServer",
                "method": "GetSongListBriefInfo",
                "param": ["uin": uin, "hostuin": uin, "offset": 0, "size": 100],
            ],
        ]
        let data = try module(try await post(payload))
        guard let v = data["v_show_songlist"] as? [[String: Any]]
                ?? data["songlist"] as? [[String: Any]] else {
            return []
        }
        return v.compactMap { item in
            let id = (item["dissid"] as? String) ?? (item["tid"] as? Int).map(String.init)
            let name = (item["dissname"] as? String) ?? (item["title"] as? String) ?? "未命名歌单"
            guard let id else { return nil }
            return PlaylistRef(id: id, name: name)
        }
    }

    // MARK: - 播放地址

    func media(mid: String, mediaMid: String, quality: QQQuality) async throws -> QQMedia {
        let filename = quality.prefix + mediaMid + "." + quality.fileExt
        let payload: [String: Any] = [
            "comm": comm(needCookie: true),
            "req_1": [
                "module": "music.vkey.GetVkey",
                "method": "UrlGetVkey",
                "param": [
                    "guid": AppConfig.qqGUID,
                    "songmid": [mid],
                    "songtype": [0],
                    "uin": AppConfig.qqUIN,
                    "loginflag": 1,
                    "platform": "20",
                    "filename": [filename],
                ],
            ],
        ]
        let root = try await post(payload)
        guard let req = root["req_1"] as? [String: Any],
              let data = req["data"] as? [String: Any],
              let info = (data["midurlinfo"] as? [[String: Any]])?.first else {
            throw AppError("vkey 返回结构异常")
        }
        let purl = (info["purl"] as? String) ?? ""
        guard !purl.isEmpty else {
            let errType = (req["errtype"] as? String) ?? (req["msg"] as? String) ?? ""
            throw AppError(Self.explain(errType: errType, quality: quality))
        }
        let sip = (data["sip"] as? [String])?.first ?? "https://ws.stream.qqmusic.qq.com/"
        let realName = (info["filename"] as? String) ?? filename
        guard let url = URL(string: sip + purl) else { throw AppError("播放地址拼接失败") }
        return QQMedia(url: url, filename: realName)
    }

    private static func explain(errType: String, quality: QQQuality) -> String {
        if errType.isEmpty { return "该音质拿不到 purl：\(quality.title) 可能需要会员或该歌曲无此音质" }
        if errType.contains("104003") || errType.contains("vkey") {
            return "vkey 获取失败（cookie 过期 / 不是会员 / 该音质未购买）"
        }
        return "音质不可用：\(errType)"
    }

    /// 加密文件（musicex footer）需要的 ekey
    func ekey(filename: String, mid: String, mediaMid: String) async throws -> String? {
        let payload: [String: Any] = [
            "comm": comm(needCookie: true),
            "req_1": [
                "module": "music.vkey.GetEVkey",
                "method": "CgiGetEVkey",
                "param": [
                    "filename": [filename],
                    "guid": AppConfig.qqGUID,
                    "songmid": [mid],
                    "songtype": [0],
                    "uin": AppConfig.qqUIN,
                    "loginflag": 1,
                    "platform": "20",
                ],
            ],
        ]
        let root = try await post(payload)
        guard let req = root["req_1"] as? [String: Any],
              let data = req["data"] as? [String: Any],
              let infos = data["midurlinfo"] as? [[String: Any]] else { return nil }
        for info in infos {
            if let e = info["ekey"] as? String, !e.isEmpty { return e }
        }
        return nil
    }

    // MARK: - 榜单（免登录，已实测）

    /// 排行榜：26 = 热歌榜，27 = 新歌榜，4 = 流行指数榜
    func toplist(topId: Int = 26, limit: Int = 30) async throws -> [Track] {
        let payload: [String: Any] = [
            "comm": comm(needCookie: false),
            "req_1": [
                "module": "musicToplist.ToplistInfoServer",
                "method": "GetDetail",
                "param": [
                    "topId": topId,
                    "offset": 0,
                    "num": limit,
                    "period": "",
                ],
            ],
        ]
        let data = try module(try await post(payload))
        guard let list = data["songInfoList"] as? [[String: Any]], !list.isEmpty else {
            throw AppError("QQ 榜单解析失败")
        }
        return list.compactMap { Self.track(from: $0) }
    }

    // MARK: - 歌词（免登录，已实测）

    /// 返回 (原文 LRC, 翻译 LRC?)；无歌词时原文为空串
    func lyrics(mid: String) async throws -> (lrc: String, translation: String?) {
        let resp = try await HTTPClient.shared.request(
            "https://c.y.qq.com/lyric/fcgi-bin/fcg_query_lyric_new.fcg",
            params: [
                "songmid": mid,
                "format": "json",
                "nobase64": "1",
                "g_tk": "5381",
            ],
            headers: ["Referer": "https://y.qq.com/"]
        )
        guard let root = try? JSONSerialization.jsonObject(with: resp.data) as? [String: Any] else {
            throw AppError("QQ 歌词响应异常（HTTP \(resp.status)）")
        }
        let lrc = (root["lyric"] as? String) ?? ""
        let trans = root["trans"] as? String
        return (lrc, (trans?.isEmpty == false) ? trans : nil)
    }

    // MARK: - JSON → Track

    static func track(from item: [String: Any]) -> Track? {
        guard let mid = item["mid"] as? String ?? (item["songmid"] as? String) else { return nil }
        let name = (item["name"] as? String) ?? (item["title"] as? String) ?? "未知歌曲"
        var singers: [String] = []
        if let arr = item["singer"] as? [[String: Any]] {
            singers = arr.compactMap { $0["name"] as? String }
        }
        var album: String?
        var artwork: URL?
        if let a = item["album"] as? [String: Any] {
            album = a["name"] as? String
            // 封面由专辑 mid 拼标准图床地址（T002 = 专辑图）
            if let albumMid = a["mid"] as? String, !albumMid.isEmpty {
                artwork = URL(string: "https://y.gtimg.cn/music/photo_new/T002R300x300M000\(albumMid).jpg")
            }
        }
        var mediaMid = mid
        if let file = item["file"] as? [String: Any], let m = file["media_mid"] as? String, !m.isEmpty {
            mediaMid = m
        }
        let interval = (item["interval"] as? Int) ?? (item["interval"] as? NSNumber)?.intValue ?? 0
        return Track(
            id: "qq:" + mid,
            source: .qq,
            title: name,
            artist: singers.isEmpty ? "未知歌手" : singers.joined(separator: " / "),
            album: album,
            duration: TimeInterval(interval),
            artworkURL: artwork,
            qqSongMid: mid,
            qqMediaMid: mediaMid,
            qqSongType: 0,
            qqInterval: interval
        )
    }
}
