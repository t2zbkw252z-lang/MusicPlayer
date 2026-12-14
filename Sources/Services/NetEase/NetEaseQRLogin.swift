import Foundation
import UIKit

/// 网易云扫码登录（新版桌面端接口 type=3，旧 weapi type=1 易触发风控）
final class NetEaseQRSession: QRLoginSession {
    private var unikey = ""
    private static let ua = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 Chrome/126.0 Safari/537.36"

    func start() async throws -> UIImage {
        let resp = try await HTTPClient.shared.request(
            "https://interface.music.163.com/api/login/qrcode/unikey",
            method: "POST",
            headers: ["User-Agent": Self.ua, "Referer": "https://music.163.com/"],
            form: ["type": "3"]
        )
        guard let root = try? JSONSerialization.jsonObject(with: resp.data) as? [String: Any],
              let key = root["unikey"] as? String, !key.isEmpty else {
            throw AppError("网易云二维码获取失败（HTTP \(resp.status)）")
        }
        unikey = key
        guard let image = makeQRImage("https://music.163.com/login?codekey=\(key)") else {
            throw AppError("二维码生成失败")
        }
        return image
    }

    func poll() async -> QRSessionStatus {
        do {
            let resp = try await HTTPClient.shared.request(
                "https://interface.music.163.com/api/login/qrcode/client/login",
                method: "POST",
                headers: ["User-Agent": Self.ua, "Referer": "https://music.163.com/"],
                form: ["key": unikey, "type": "3"]
            )
            guard let root = try? JSONSerialization.jsonObject(with: resp.data) as? [String: Any],
                  let code = root["code"] as? Int else {
                return .failed("网易云状态解析失败（HTTP \(resp.status)）")
            }
            switch code {
            case 801:
                return .waiting
            case 802:
                return .scanned
            case 800:
                return .expired
            case 803:
                var cookies = resp.cookies
                // 803 的 Set-Cookie 带 MUSIC_U 等；没有就从响应体 cookie 字段取
                if cookies["MUSIC_U"] == nil,
                   let cookieStr = root["cookie"] as? String {
                    for part in cookieStr.split(separator: ";") {
                        let kv = part.split(separator: "=", maxSplits: 1)
                        if kv.count == 2 {
                            cookies[String(kv[0]).trimmingCharacters(in: .whitespaces)] =
                                String(kv[1]).trimmingCharacters(in: .whitespaces)
                        }
                    }
                }
                guard cookies["MUSIC_U"] != nil else {
                    return .failed("登录成功但没拿到 MUSIC_U")
                }
                if cookies["os"] == nil { cookies["os"] = "pc" }
                let nickname = (root["nickname"] as? String) ?? ""
                return .done(cookie: HTTPClient.cookieHeader(cookies), nickname: nickname)
            case -462, 8821:
                return .failed("网易云触发风控（\(code)），换个网络或稍后再试")
            default:
                return .failed("网易云登录状态码 \(code)")
            }
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}
