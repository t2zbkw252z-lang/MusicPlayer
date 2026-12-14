import Foundation
import UIKit
import CommonCrypto

/// 酷狗扫码登录（login-user.kugou.com v2，web 签名）
final class KugouQRSession: QRLoginSession {
    private var qrcode = ""
    private static let salt = "NVPh5oo715z5DIWAeQlhMDsWXXQV4hwt"

    private static func md5(_ s: String) -> String {
        var digest = [UInt8](repeating: 0, count: Int(CC_MD5_DIGEST_LENGTH))
        _ = s.withCString { CC_MD5($0, CC_LONG(strlen($0)), &digest) }
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func signedRequest(_ path: String, _ extra: [String: String]) async throws -> [String: Any] {
        var params: [String: String] = [
            "dfid": "-", "mid": "-", "uuid": "-",
            "appid": "1005", "clientver": "20489",
            "clienttime": String(Int(Date().timeIntervalSince1970)),
        ]
        for (k, v) in extra { params[k] = v }
        let joined = params.map { "\($0.key)=\($0.value)" }.sorted().joined()
        params["signature"] = Self.md5(Self.salt + joined + Self.salt)
        let resp = try await HTTPClient.shared.request(
            "https://login-user.kugou.com\(path)",
            params: params,
            headers: [
                "User-Agent": "Android15-1070-11083-46-0-DiscoveryDRADProtocol-wifi",
                "dfid": "-", "mid": "-",
                "kg-rc": "1", "kg-thash": "5d816a0", "kg-rec": "1",
                "kg-rf": "B9EDA08A64250DEFFBCADDEE00F8F25F",
                "clienttime": params["clienttime"] ?? "",
            ]
        )
        guard let root = try? JSONSerialization.jsonObject(with: resp.data) as? [String: Any] else {
            throw AppError("酷狗响应异常（HTTP \(resp.status)）")
        }
        return root
    }

    func start() async throws -> UIImage {
        let root = try await signedRequest("/v2/qrcode", [
            "appid": "1001", "type": "1", "plat": "4",
            "qrcode_txt": "https://h5.kugou.com/apps/loginQRCode/html/index.html?appid=1005&",
            "srcappid": "2919",
        ])
        guard let data = root["data"] as? [String: Any],
              let key = data["qrcode"] as? String, !key.isEmpty else {
            let code = (root["error_code"] as? Int) ?? -1
            throw AppError("酷狗二维码获取失败（error_code=\(code)）")
        }
        qrcode = key
        if let img = data["qrcode_img"] as? String,
           let comma = img.firstIndex(of: ","),
           let raw = Data(base64Encoded: String(img[img.index(after: comma)...])),
           let image = UIImage(data: raw) {
            return image
        }
        guard let image = makeQRImage("https://h5.kugou.com/apps/loginQRCode/html/index.html?qrcode=\(key)") else {
            throw AppError("二维码生成失败")
        }
        return image
    }

    func poll() async -> QRSessionStatus {
        do {
            let root = try await signedRequest("/v2/get_userinfo_qrcode", [
                "plat": "4", "appid": "1005", "srcappid": "2919", "qrcode": qrcode,
            ])
            guard let data = root["data"] as? [String: Any],
                  let status = data["status"] as? Int else {
                return .failed("酷狗状态解析失败")
            }
            switch status {
            case 1:
                return .waiting
            case 2:
                return .scanned
            case 0:
                return .expired
            case 4:
                let token = (data["token"] as? String) ?? ""
                let userid = (data["userid"] as? Int).map(String.init)
                    ?? (data["userid"] as? String) ?? ""
                guard !token.isEmpty else { return .failed("登录成功但没拿到 token") }
                let nickname = (data["nickname"] as? String) ?? userid
                return .done(cookie: "token=\(token); userid=\(userid)", nickname: nickname)
            default:
                return .failed("酷狗登录状态 \(status)")
            }
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}
