import Foundation
import CommonCrypto
import Security

/// 网易云音乐 weapi（网页端同一套加密接口）
enum NetEaseCrypto {
    private static let presetKey = "0CoJUm6Qyw8W8jud"
    private static let iv = "0102030405060708"
    private static let modulusHex = "00e0b509f6259df8642dbc35662901477df22677ec152b5ff68ace615bb7b725152b3ab17a876aea8a5aa76d2e417629ec4ee341f56135fccf695280104e0312ecbda92557c93870114af6c9d05c4f7f0c3685b7a46bee255932575cce10b424d813cfe4875d3e82047b97ddef52741d546b8e289dc6935b3ece0462db0a22b8e7"

    static func encrypt(_ payload: [String: Any]) throws -> [String: String] {
        let json = try JSONSerialization.data(withJSONObject: payload)
        let randomKey = randomString(16)
        let first = try aesCBC(json, key: presetKey)
        let second = try aesCBC(Data(first.base64EncodedString().utf8), key: randomKey)
        let encSecKey = try rsaEncrypt(String(randomKey.reversed()))
        return ["params": second.base64EncodedString(), "encSecKey": encSecKey]
    }

    private static func randomString(_ n: Int) -> String {
        let chars = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        return String((0..<n).map { _ in chars.randomElement()! })
    }

    private static func aesCBC(_ data: Data, key: String) throws -> Data {
        let keyData = Data(key.utf8)
        let ivData = Data(iv.utf8)
        var out = Data(count: data.count + kCCBlockSizeAES128)
        let outCapacity = out.count
        var outLen = 0
        let status = out.withUnsafeMutableBytes { outBuf in
            data.withUnsafeBytes { inBuf in
                keyData.withUnsafeBytes { keyBuf in
                    ivData.withUnsafeBytes { ivBuf in
                        CCCrypt(CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES),
                                CCOptions(kCCOptionPKCS7Padding),
                                keyBuf.baseAddress, kCCKeySizeAES128,
                                ivBuf.baseAddress,
                                inBuf.baseAddress, data.count,
                                outBuf.baseAddress, outCapacity, &outLen)
                    }
                }
            }
        }
        guard status == kCCSuccess else { throw AppError("网易云加密失败") }
        return out.prefix(outLen)
    }

    /// RSA 原始加密（无填充），公钥由 modulus/exponent 现场组 DER
    private static func rsaEncrypt(_ text: String) throws -> String {
        let modulus = Data(hex: modulusHex)
        let exponent = Data([0x01, 0x00, 0x01])
        func derInt(_ d: Data) -> Data {
            var body = d
            if let first = body.first, first & 0x80 != 0 { body = Data([0]) + body }
            return Data([0x02]) + derLen(body.count) + body
        }
        func derLen(_ n: Int) -> Data {
            if n < 128 { return Data([UInt8(n)]) }
            var bytes: [UInt8] = []
            var v = n
            while v > 0 { bytes.insert(UInt8(v & 0xFF), at: 0); v >>= 8 }
            return Data([0x80 | UInt8(bytes.count)] + bytes)
        }
        let inner = derInt(modulus) + derInt(exponent)
        let der = Data([0x30]) + derLen(inner.count) + inner
        var error: Unmanaged<CFError>?
        guard let key = SecKeyCreateWithData(der as CFData,
                                             [kSecAttrKeyType: kSecAttrKeyTypeRSA,
                                              kSecAttrKeyClass: kSecAttrKeyClassPublic] as CFDictionary,
                                             &error) else {
            throw AppError("网易云 RSA 公钥构建失败")
        }
        // 左侧补零到 128 字节
        var plain = Data(text.utf8)
        if plain.count < 128 { plain = Data(count: 128 - plain.count) + plain }
        guard let cipher = SecKeyCreateEncryptedData(key, .rsaEncryptionRaw, plain as CFData, &error) else {
            throw AppError("网易云 RSA 加密失败")
        }
        return (cipher as Data).map { String(format: "%02x", $0) }.joined()
    }
}

extension Data {
    init(hex: String) {
        var data = Data()
        var idx = hex.startIndex
        while idx < hex.endIndex {
            let next = hex.index(idx, offsetBy: 2, limitedBy: hex.endIndex) ?? hex.endIndex
            if let byte = UInt8(hex[idx..<next], radix: 16) { data.append(byte) }
            idx = next
        }
        self = data
    }
}

final class NetEaseAPI {
    static let shared = NetEaseAPI()
    private init() {}

    private func weapi(_ path: String, _ payload: [String: Any]) async throws -> [String: Any] {
        var body = payload
        let csrf = AppConfig.cookieValue("__csrf", in: AppConfig.neteaseCookie) ?? ""
        body["csrf_token"] = csrf
        let form = try NetEaseCrypto.encrypt(body)
        let resp = try await HTTPClient.shared.request(
            "https://music.163.com\(path)?csrf_token=\(csrf)",
            method: "POST",
            headers: ["Referer": "https://music.163.com/",
                      "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 Chrome/126.0 Safari/537.36"],
            form: form,
            cookie: AppConfig.neteaseCookie.isEmpty ? "os=pc" : AppConfig.neteaseCookie
        )
        guard let root = try? JSONSerialization.jsonObject(with: resp.data) as? [String: Any] else {
            throw AppError("网易云响应异常（HTTP \(resp.status)）")
        }
        if let code = root["code"] as? Int, code == -462 || code == 8821 {
            throw AppError("网易云触发风控（\(code)），稍后再试或换个网络")
        }
        return root
    }

    func search(_ keyword: String, limit: Int = 30) async throws -> [Track] {
        let root = try await weapi("/weapi/search/get", [
            "s": keyword, "type": 1, "limit": limit, "offset": 0,
        ])
        guard let result = root["result"] as? [String: Any],
              let songs = result["songs"] as? [[String: Any]] else {
            throw AppError("网易云没有搜到结果")
        }
        return songs.compactMap { Self.track(from: $0) }
    }

    static func track(from item: [String: Any]) -> Track? {
        guard let id = item["id"] as? Int else { return nil }
        let name = (item["name"] as? String) ?? "未知歌曲"
        var singers: [String] = []
        if let arr = item["artists"] as? [[String: Any]] {
            singers = arr.compactMap { $0["name"] as? String }.filter { !$0.isEmpty }
        }
        var album: String?
        if let al = item["album"] as? [String: Any] {
            album = al["name"] as? String
        }
        let duration = (item["duration"] as? Int) ?? 0
        return Track(
            id: "netease:\(id)", source: .netease, title: name,
            artist: singers.isEmpty ? "未知歌手" : singers.joined(separator: " / "),
            album: album, duration: duration > 0 ? Double(duration) / 1000 : nil,
            neteaseID: id
        )
    }

    /// 播放地址：登录后优先无损，失败降级
    func playURL(id: Int) async throws -> URL {
        let levels = AppConfig.neteaseLoggedIn ? ["lossless", "exhigh", "standard"] : ["exhigh", "standard"]
        var lastError: Error?
        for level in levels {
            do {
                let root = try await weapi("/weapi/song/enhance/player/url/v1", [
                    "ids": "[\(id)]", "level": level, "encodeType": "flac",
                ])
                if let data = root["data"] as? [[String: Any]],
                   let first = data.first,
                   let urlStr = first["url"] as? String, !urlStr.isEmpty,
                   let url = URL(string: urlStr) {
                    return url
                }
                lastError = AppError("网易云该音质无播放地址（可能需会员）")
            } catch {
                lastError = error
            }
        }
        throw lastError ?? AppError("网易云播放地址获取失败")
    }
}
