import Foundation

enum AppConfig {
    private static let d = UserDefaults.standard

    static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    // MARK: Jamendo

    static var jamendoClientID: String {
        get { d.string(forKey: "jamendo.clientID") ?? "" }
        set { d.set(newValue, forKey: "jamendo.clientID") }
    }

    // MARK: QQ 音乐

    /// 形如: uin=o0123456789; qm_keyst=Q_H_L_xxx; qqmusic_key=Q_H_L_xxx; ...
    static var qqCookie: String {
        get { d.string(forKey: "qq.cookie") ?? "" }
        set { d.set(newValue, forKey: "qq.cookie") }
    }

    static var qqQuality: QQQuality {
        get { QQQuality(rawValue: d.string(forKey: "qq.quality") ?? "") ?? .mp3_320 }
        set { d.set(newValue.rawValue, forKey: "qq.quality") }
    }

    static var qqGUID: String {
        if let g = d.string(forKey: "qq.guid"), !g.isEmpty { return g }
        let g = QQGUID.make()
        d.set(g, forKey: "qq.guid")
        return g
    }

    static var qqUIN: String {
        let raw = cookieValue("uin", in: qqCookie)
            ?? cookieValue("wxuin", in: qqCookie)
            ?? cookieValue("p_uin", in: qqCookie)
            ?? "0"
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("o") { return String(trimmed.dropFirst()) }
        if trimmed.hasPrefix("O") { return String(trimmed.dropFirst()) }
        return trimmed
    }

    /// 是否已填入看起来像样的会员 cookie
    static var qqLoggedIn: Bool {
        let c = qqCookie
        return !c.isEmpty && (c.contains("qm_keyst") || c.contains("qqmusic_key"))
    }

    // MARK: 网易云 / 酷狗

    static var neteaseCookie: String {
        get { d.string(forKey: "netease.cookie") ?? "" }
        set { d.set(newValue, forKey: "netease.cookie") }
    }
    static var neteaseNickname: String {
        get { d.string(forKey: "netease.nickname") ?? "" }
        set { d.set(newValue, forKey: "netease.nickname") }
    }
    static var neteaseLoggedIn: Bool { neteaseCookie.contains("MUSIC_U") }

    static var kugouCookie: String {
        get { d.string(forKey: "kugou.cookie") ?? "" }
        set { d.set(newValue, forKey: "kugou.cookie") }
    }
    static var kugouNickname: String {
        get { d.string(forKey: "kugou.nickname") ?? "" }
        set { d.set(newValue, forKey: "kugou.nickname") }
    }
    static var kugouLoggedIn: Bool {
        let c = kugouCookie
        return c.contains("KuGoo") || c.contains("kugou") || c.contains("userid") || c.contains("token")
    }

    static func cookieValue(_ name: String, in cookie: String) -> String? {
        for part in cookie.split(separator: ";") {
            let kv = part.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard kv.count == 2 else { continue }
            if kv[0].trimmingCharacters(in: .whitespaces) == name {
                return String(kv[1]).trimmingCharacters(in: .whitespaces)
            }
        }
        return nil
    }
}

/// QQ 音乐的音质档位：前三档是 fcg 接口的 filename 前缀
enum QQQuality: String, CaseIterable, Identifiable {
    case mp3_128
    case mp3_320
    case flac
    case hiresFlac

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mp3_128: return "128k MP3"
        case .mp3_320: return "320k MP3"
        case .flac: return "FLAC 无损"
        case .hiresFlac: return "Hi-Res 24bit"
        }
    }

    /// 请求 filename 用的前缀（M500 = 128k mp3, M800 = 320k mp3, F000 = flac, RS01 = hi-res)
    var prefix: String {
        switch self {
        case .mp3_128: return "M500"
        case .mp3_320: return "M800"
        case .flac: return "F000"
        case .hiresFlac: return "RS01"
        }
    }

    var fileExt: String {
        switch self {
        case .mp3_128, .mp3_320: return "mp3"
        case .flac, .hiresFlac: return "flac"
        }
    }

    /// flac / hi-res 拿到的是 QMC2 加密文件，必须先解密再播
    var encrypted: Bool { self == .flac || self == .hiresFlac }

    var requiresVIP: Bool { self != .mp3_128 }
}

enum QQGUID {
    static func make() -> String {
        var s = ""
        for i in 0..<10 {
            if i == 0 {
                s += String(Int.random(in: 1...9))
            } else {
                s += String(Int.random(in: 0...9))
            }
        }
        return s
    }
}
