import Foundation

/// QQ 音乐扫码登录（ptlogin2 互联流程，与 y.qq.com 网页登录同一套）
/// ptqrshow 出码 → ptqrlogin 轮询 → check_sig 拿 p_skey →
/// graph.qq.com/oauth2.0/authorize 拿 code → QQConnectLogin.LoginServer/QQLogin 换 musickey
enum QQQRLogin {
    enum Status {
        case waiting
        case scanned
        case expired
        case done(cookie: String, uin: String)
        case failed(String)
    }

    private static let desktopUA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"

    static func hash33(_ s: String, seed: UInt64 = 0) -> UInt64 {
        var h = seed
        for c in s.unicodeScalars {
            h = (h << 5) &+ h &+ UInt64(c.value)
        }
        return h & 0x7FFF_FFFF
    }

    /// 返回二维码图片数据 + qrsig（轮询凭据）
    static func start() async throws -> (image: Data, qrsig: String) {
        let resp = try await HTTPClient.shared.request(
            "https://ssl.ptlogin2.qq.com/ptqrshow",
            params: [
                "appid": "716027609", "e": "2", "l": "M", "s": "3", "d": "72", "v": "4",
                "t": String(Double.random(in: 0..<1)),
                "daid": "383", "pt_3rd_aid": "100497308",
            ],
            headers: ["Referer": "https://xui.ptlogin2.qq.com/", "User-Agent": desktopUA]
        )
        guard resp.status == 200, !resp.data.isEmpty else {
            throw AppError("二维码获取失败（HTTP \(resp.status)）")
        }
        guard let qrsig = resp.cookies["qrsig"], !qrsig.isEmpty else {
            throw AppError("二维码获取失败：没有 qrsig")
        }
        return (resp.data, qrsig)
    }

    static func poll(qrsig: String) async -> Status {
        do {
            let resp = try await HTTPClient.shared.request(
                "https://ssl.ptlogin2.qq.com/ptqrlogin",
                params: [
                    "u1": "https://graph.qq.com/oauth2.0/login_jump",
                    "ptqrtoken": String(hash33(qrsig)),
                    "ptredirect": "0", "h": "1", "t": "1", "g": "1", "from_ui": "1",
                    "ptlang": "2052",
                    "action": "0-0-\(Int(Date().timeIntervalSince1970 * 1000))",
                    "js_ver": "20102616", "js_type": "1", "pt_uistyle": "40",
                    "aid": "716027609", "daid": "383", "pt_3rd_aid": "100497308",
                    "has_onekey": "1",
                ],
                headers: ["Referer": "https://xui.ptlogin2.qq.com/", "User-Agent": desktopUA],
                cookie: "qrsig=\(qrsig)"
            )
            let args = parsePtuiCB(resp.text)
            guard let code = args.first, let codeInt = Int(code) else {
                return .failed("状态解析失败：\(String(resp.text.prefix(80)))")
            }
            switch codeInt {
            case 66:
                return .waiting
            case 67:
                return .scanned
            case 65:
                return .expired
            case 0:
                guard args.count >= 3,
                      let sigx = capture("ptsigx=(.+?)&s_url", in: args[2]),
                      let uin = capture("uin=(.+?)&service", in: args[2]) else {
                    return .failed("登录成功但凭据解析失败")
                }
                let cookie = try await authorize(uin: uin, sigx: sigx)
                return .done(cookie: cookie, uin: uin)
            default:
                let msg = args.count > 4 ? args[4] : "状态码 \(codeInt)"
                return .failed(msg.isEmpty ? "登录失败（\(codeInt)）" : msg)
            }
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    // MARK: - 换票

    private static func authorize(uin: String, sigx: String) async throws -> String {
        // 1. check_sig 拿 p_skey 等 cookie
        let check = try await HTTPClient.shared.request(
            "https://ssl.ptlogin2.graph.qq.com/check_sig",
            params: [
                "uin": uin, "pttype": "1", "service": "ptqrlogin", "nodirect": "0",
                "ptsigx": sigx,
                "s_url": "https://graph.qq.com/oauth2.0/login_jump",
                "ptlang": "2052", "ptredirect": "100",
                "aid": "716027609", "daid": "383",
                "j_later": "0", "low_login_hour": "0", "regmaster": "0",
                "pt_login_type": "3", "pt_aid": "0", "pt_aaid": "16", "pt_light": "0",
                "pt_3rd_aid": "100497308",
            ],
            headers: ["Referer": "https://xui.ptlogin2.qq.com/", "User-Agent": desktopUA]
        )
        let cookies = check.cookies
        guard let pSkey = cookies["p_skey"], !pSkey.isEmpty else {
            throw AppError("换票失败：没拿到 p_skey（HTTP \(check.status)）")
        }

        // 2. oauth authorize 拿 code
        let auth = try await HTTPClient.shared.request(
            "https://graph.qq.com/oauth2.0/authorize",
            method: "POST",
            headers: ["Referer": "https://xui.ptlogin2.qq.com/", "User-Agent": desktopUA],
            form: [
                "response_type": "code",
                "client_id": "100497308",
                "redirect_uri": "https://y.qq.com/portal/wx_redirect.html?login_type=1&surl=https://y.qq.com/",
                "scope": "get_user_info,get_app_friends",
                "state": "state", "switch": "", "from_ptlogin": "1", "src": "1",
                "update_auth": "1", "openapi": "1010_1030",
                "g_tk": String(hash33(pSkey, seed: 5381)),
                "auth_time": String(Int(Date().timeIntervalSince1970 * 1000)),
                "ui": UUID().uuidString,
            ],
            cookie: HTTPClient.cookieHeader(cookies)
        )
        let location = auth.headers.first { $0.key.lowercased() == "location" }?.value ?? ""
        guard let code = capture("code=(.+?)(?:&|$)", in: location) else {
            throw AppError("换票失败：没拿到 code（HTTP \(auth.status)）")
        }

        // 3. QQLogin 换 musickey
        let payload: [String: Any] = [
            "comm": [
                "ct": 24, "cv": 4747474, "format": "json",
                "inCharset": "utf-8", "outCharset": "utf-8", "notice": 0,
                "platform": "yqq.json", "needNewCode": 1, "uin": "0",
                "g_tk": 5381, "tmeLoginType": 2,
            ],
            "req_1": [
                "module": "QQConnectLogin.LoginServer",
                "method": "QQLogin",
                "param": ["code": code],
            ],
        ]
        let login = try await HTTPClient.shared.request(
            "https://u.y.qq.com/cgi-bin/musicu.fcg",
            method: "POST",
            headers: ["Referer": "https://y.qq.com/", "User-Agent": desktopUA],
            jsonBody: payload
        )
        guard let root = try? JSONSerialization.jsonObject(with: login.data) as? [String: Any],
              let req = root["req_1"] as? [String: Any] else {
            throw AppError("QQLogin 响应异常（HTTP \(login.status)）")
        }
        if let c = req["code"] as? Int, c != 0 {
            throw AppError("QQLogin 返回 code=\(c)")
        }
        guard let data = req["data"] as? [String: Any] else {
            throw AppError("QQLogin 缺少 data")
        }
        let musickey = (data["musickey"] as? String) ?? ""
        let musicid = (data["musicid"] as? Int).map(String.init)
            ?? (data["str_musicid"] as? String) ?? uin
        guard !musickey.isEmpty else {
            throw AppError("QQLogin 没返回 musickey")
        }
        var parts = [
            "uin=o\(musicid)",
            "qm_keyst=\(musickey)",
            "qqmusic_key=\(musickey)",
            "login_type=2",
        ]
        if let v = data["openid"] as? String, !v.isEmpty { parts.append("psrf_qqopenid=\(v)") }
        if let v = data["refresh_token"] as? String, !v.isEmpty { parts.append("psrf_qqrefresh_token=\(v)") }
        if let v = data["access_token"] as? String, !v.isEmpty { parts.append("psrf_qqaccess_token=\(v)") }
        if let v = data["musickeyCreateTime"] as? Int { parts.append("psrf_musickey_createtime=\(v)") }
        if let v = data["expired_at"] as? Int { parts.append("psrf_access_token_expiresAt=\(v)") }
        return parts.joined(separator: "; ")
    }

    // MARK: - 解析

    private static func parsePtuiCB(_ text: String) -> [String] {
        guard let start = text.firstIndex(of: "("),
              let end = text.lastIndex(of: ")") else { return [] }
        let inner = String(text[text.index(after: start)..<end])
        var args: [String] = []
        var current = ""
        var inQuote = false
        var escaped = false
        for ch in inner {
            if escaped {
                current.append(ch)
                escaped = false
            } else if ch == "\\" {
                escaped = true
            } else if ch == "'" {
                inQuote.toggle()
            } else if ch == "," && !inQuote {
                args.append(current)
                current = ""
            } else {
                current.append(ch)
            }
        }
        args.append(current)
        return args
    }

    private static func capture(_ pattern: String, in text: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              m.numberOfRanges > 1,
              let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }
}
