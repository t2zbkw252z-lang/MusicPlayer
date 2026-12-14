import Foundation

/// QQ 音乐加密音频解密器
///
/// 覆盖三类：
/// 1. QMC1 静态表：.qmc0 / .qmc3 / .qmcflac / .qmcogg —— 128 字节轮转表 XOR
/// 2. QMC2（QTag / V1 footer）：.mflac / .mgg —— ekey → TC-TEA → Map / RC4 流密码
/// 3. musicex footer：文件里没有 ekey，需要从接口 music.vkey.GetEVkey 现取
///
/// 解密后统一嗅探真实格式（fLaC / OggS / ID3 / ftyp）返回扩展名。
enum QMCError: LocalizedError {
    case noKey
    case badKey
    case unknownFormat
    case decryptMismatch

    var errorDescription: String? {
        switch self {
        case .noKey: return "文件里没有 ekey，且未传入密钥（musicex 需要 GetEVkey 现取）"
        case .badKey: return "ekey 解析失败"
        case .unknownFormat: return "不是可识别的 QMC 容器"
        case .decryptMismatch: return "解密后头部校验失败（key 不匹配）"
        }
    }
}

enum QMCDecryptor {

    // MARK: - 入口

    static func decrypt(_ data: Data, ekey: String?, filename: String) throws -> (data: Data, ext: String) {
        let lower = filename.lowercased()
        let bytes = [UInt8](data)
        guard bytes.count > 16 else { throw QMCError.unknownFormat }

        // QMC1：静态表，直接全量 XOR
        if lower.hasSuffix(".qmc0") || lower.hasSuffix(".qmc3")
            || lower.hasSuffix(".qmcflac") || lower.hasSuffix(".qmcogg") || lower.hasSuffix(".qmc") {
            var seed = Seed()
            var out = [UInt8](repeating: 0, count: bytes.count)
            for i in 0..<bytes.count { out[i] = bytes[i] ^ seed.next() }
            let ext = sniff(out)
            guard ext != "bin" else { throw QMCError.decryptMismatch }
            return (Data(out), ext)
        }

        // QMC2：footer 定位 + ekey 派生
        let footer = detectFooter(bytes)
        guard footer.kind != .unknown else { throw QMCError.unknownFormat }

        let keyString = footer.ekey ?? ekey
        guard let ks = keyString, !ks.isEmpty else { throw QMCError.noKey }
        let key = try parseEkey(ks)

        let audio = Array(bytes[0..<footer.audioLen])
        let plain: [UInt8]
        if key.count > 300 {
            plain = QmcRC4(key: key).decrypt(audio)
        } else {
            plain = QmcMap(key: key).decrypt(audio)
        }
        let ext = sniff(plain)
        guard ext != "bin" else { throw QMCError.decryptMismatch }
        return (Data(plain), ext)
    }

    static func looksEncrypted(_ filename: String) -> Bool {
        let l = filename.lowercased()
        let magic = [".mflac", ".mflac0", ".mflach", ".mgg", ".mgg0", ".mggl",
                     ".mmp4", ".qmc0", ".qmc3", ".qmcflac", ".qmcogg", ".qmc"]
        return magic.contains { l.hasSuffix($0) }
    }

    // MARK: - 容器嗅探

    static func sniff(_ b: [UInt8]) -> String {
        guard b.count > 8 else { return "bin" }
        if b[0] == 0x66, b[1] == 0x4C, b[2] == 0x61, b[3] == 0x43 { return "flac" }      // fLaC
        if b[0] == 0x4F, b[1] == 0x67, b[2] == 0x67, b[3] == 0x53 { return "ogg" }       // OggS
        if b[0] == 0x49, b[1] == 0x44, b[2] == 0x33 { return "mp3" }                      // ID3
        if b[0] == 0xFF, (b[1] & 0xE0) == 0xE0 { return "mp3" }
        if b[4] == 0x66, b[5] == 0x74, b[6] == 0x79, b[7] == 0x70 { return "m4a" }        // ftyp
        return "bin"
    }

    // MARK: - QMC1 静态表

    private static let seedMap: [[UInt8]] = [
        [0x4a, 0xd6, 0xca, 0x90, 0x67, 0xf7, 0x52],
        [0x5e, 0x95, 0x23, 0x9f, 0x13, 0x11, 0x7e],
        [0x47, 0x74, 0x3d, 0x90, 0xaa, 0x3f, 0x51],
        [0xc6, 0x09, 0xd5, 0x9f, 0xfa, 0x66, 0xf9],
        [0xf3, 0xd6, 0xa1, 0x90, 0xa0, 0xf7, 0xf0],
        [0x1d, 0x95, 0xde, 0x9f, 0x84, 0x11, 0xf4],
        [0x0e, 0x74, 0xbb, 0x90, 0xbc, 0x3f, 0x92],
        [0x00, 0x09, 0x5b, 0x9f, 0x62, 0x66, 0xa1],
    ]

    private struct Seed {
        var x = -1
        var y = 8
        var dx = 1
        var index = -1

        mutating func next() -> UInt8 {
            while true {
                index += 1
                var ret: UInt8
                if x < 0 {
                    dx = 1
                    y = (8 - y) % 8
                    ret = 0xC3
                } else if x > 6 {
                    dx = -1
                    y = 7 - y
                    ret = 0xD8
                } else {
                    ret = QMCDecryptor.seedMap[y][x]
                }
                x += dx
                if index == 0x8000 || (index > 0x8000 && (index + 1) % 0x8000 == 0) { continue }
                return ret
            }
        }
    }

    // MARK: - footer

    struct Footer {
        enum Kind { case qtag, v1, musicex, unknown }
        var kind: Kind = .unknown
        var audioLen: Int = 0
        var ekey: String? = nil
        var filename: String? = nil
    }

    static func detectFooter(_ b: [UInt8]) -> Footer {
        let n = b.count
        guard n > 16 else { return Footer(kind: .unknown, audioLen: n) }

        // musicex: [audio][meta][u32le footer_size]["musicex\0"]
        if Array(b[(n - 8)..<n]) == Array("musicex\u{0}".utf8) {
            let footerSize = Int(le32(b, n - 16))
            if footerSize > 0 && footerSize < n {
                return Footer(kind: .musicex, audioLen: n - footerSize)
            }
        }

        // QTag: [audio][ekey,songid,ver][u32be meta_len]["QTag"]
        if Array(b[(n - 4)..<n]) == Array("QTag".utf8) {
            let metaLen = Int(be32(b, n - 8))
            if metaLen > 0 && metaLen < n - 8 {
                let meta = Array(b[(n - 8 - metaLen)..<(n - 8)])
                let text = String(decoding: meta, as: UTF8.self)
                let ekey = text.split(separator: ",").first.map(String.init)
                return Footer(kind: .qtag, audioLen: n - 8 - metaLen, ekey: ekey)
            }
        }

        // V1: [audio][raw key][u32le key_len]
        let keySize = Int(le32(b, n - 4))
        if keySize > 0 && keySize <= 0x400 && keySize < n {
            let keyBytes = Array(b[(n - 4 - keySize)..<(n - 4)])
            let ekey = Data(keyBytes).base64EncodedString()
            return Footer(kind: .v1, audioLen: n - 4 - keySize, ekey: ekey)
        }

        return Footer(kind: .unknown, audioLen: n)
    }

    // MARK: - TC-TEA

    private static let delta: UInt32 = 0x9E3779B9
    private static let rounds = 16
    private static let simpleKey: [UInt8] = [0x69, 0x56, 0x46, 0x38, 0x2B, 0x20, 0x15, 0x0B]
    private static let encV2Prefix = Array("QQMusic EncV2,Key:".utf8)
    private static let encV2Stage1 = Array("386ZJY!@#*$%^&)(".utf8)
    private static let encV2Stage2 = Array("**#!(#$%&^a1cZ,T".utf8)

    private static func be32(_ b: [UInt8], _ o: Int) -> UInt32 {
        (UInt32(b[o]) << 24) | (UInt32(b[o + 1]) << 16) | (UInt32(b[o + 2]) << 8) | UInt32(b[o + 3])
    }

    static func le32(_ b: [UInt8], _ o: Int) -> UInt32 {
        UInt32(b[o]) | (UInt32(b[o + 1]) << 8) | (UInt32(b[o + 2]) << 16) | (UInt32(b[o + 3]) << 24)
    }

    private static func putBE32(_ v: UInt32, _ b: inout [UInt8], _ o: Int) {
        b[o] = UInt8((v >> 24) & 0xFF)
        b[o + 1] = UInt8((v >> 16) & 0xFF)
        b[o + 2] = UInt8((v >> 8) & 0xFF)
        b[o + 3] = UInt8(v & 0xFF)
    }

    private static func teaRound(_ v: UInt32, _ total: UInt32, _ k1: UInt32, _ k2: UInt32) -> UInt32 {
        (((v << 4) &+ k1) ^ (total &+ v) ^ ((v >> 5) &+ k2))
    }

    private static func teaBlock(_ block: [UInt8], _ k: [UInt32]) -> [UInt8] {
        var y = be32(block, 0)
        var z = be32(block, 4)
        var total = delta &* UInt32(rounds)
        for _ in 0..<rounds {
            z = z &- teaRound(y, total, k[2], k[3])
            y = y &- teaRound(z, total, k[0], k[1])
            total = total &- delta
        }
        var out = [UInt8](repeating: 0, count: 8)
        putBE32(y, &out, 0)
        putBE32(z, &out, 4)
        return out
    }

    /// tc_tea 公开解密：PadLen|Padding|Salt|Body|Zero(7)，块间链式
    private static func teaDecrypt(_ data: [UInt8], _ key: [UInt8]) -> [UInt8]? {
        guard key.count >= 16, data.count >= 16, data.count % 8 == 0 else { return nil }
        let k: [UInt32] = [be32(key, 0), be32(key, 4), be32(key, 8), be32(key, 12)]
        let n = data.count
        var buf = data

        var head = Array(buf[0..<8])
        head = teaBlock(head, k)
        buf.replaceSubrange(0..<8, with: head)

        var i = 8
        while i < n {
            for j in 0..<8 { buf[i + j] ^= buf[i - 8 + j] }
            let blk = teaBlock(Array(buf[i..<i + 8]), k)
            buf.replaceSubrange(i..<i + 8, with: blk)
            i += 8
        }

        i = 8
        while i < n { buf[i] ^= data[i - 8]; i += 1 }

        let pad = Int(buf[0] & 0x07)
        let start = 1 + pad + 2
        let end = n - 7
        guard end > start else { return nil }
        if buf[end..<n].contains(where: { $0 != 0 }) { return nil }
        return Array(buf[start..<end])
    }

    static func parseEkey(_ ekey: String) throws -> [UInt8] {
        let cleaned = ekey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let rawData = Data(base64Encoded: cleaned) else { throw QMCError.badKey }
        var raw = [UInt8](rawData)

        if raw.count >= encV2Prefix.count, Array(raw[0..<encV2Prefix.count]) == encV2Prefix {
            let body = Array(raw[encV2Prefix.count...])
            guard let stage1 = teaDecrypt(body, encV2Stage1),
                  let stage2 = teaDecrypt(stage1, encV2Stage2),
                  let decoded = Data(base64Encoded: Data(stage2)) else { throw QMCError.badKey }
            raw = [UInt8](decoded)
        }

        guard raw.count >= 8 else { throw QMCError.badKey }
        let header = Array(raw[0..<8])
        let body = Array(raw[8...])
        if body.isEmpty { return header }

        var tk = [UInt8](repeating: 0, count: 16)
        var i = 0
        while i < 16 {
            tk[i] = simpleKey[i / 2]
            tk[i + 1] = header[i / 2]
            i += 2
        }
        if let plain = teaDecrypt(body, tk) { return header + plain }
        return raw
    }

    // MARK: - QMC2 Map（短 key）

    struct QmcMap {
        let table: [UInt8]

        init(key: [UInt8]) {
            let n = key.count
            var t = [UInt8](repeating: 0, count: 0x8000)
            if n > 0 {
                for o in 0..<0x8000 {
                    let idx = (o * o + 71214) % n
                    let v = Int(key[idx])
                    let rot = (idx + 4) & 0x07
                    t[o] = UInt8(((v << rot) & 0xFF) | (v >> rot))
                }
            }
            self.table = t
        }

        func decrypt(_ data: [UInt8]) -> [UInt8] {
            var out = data
            for i in 0..<out.count {
                let o = i <= 0x7FFF ? i : i % 0x7FFF
                out[i] ^= table[o]
            }
            return out
        }
    }

    // MARK: - QMC2 RC4（长 key，少见）

    struct QmcRC4 {
        private let key: [UInt8]
        private let n: Int
        private let s0: [UInt8]
        private let base: UInt32

        init(key: [UInt8]) {
            self.key = key
            self.n = key.count
            var s: [UInt8]
            if n > 256 {
                s = (0..<n).map { UInt8($0 & 0xFF) }
            } else {
                s = (0..<n).map { UInt8($0) }
            }
            var j = 0
            if n > 0 {
                for i in 0..<n {
                    j = (j + Int(s[i]) + Int(key[i])) % n
                    s.swapAt(i, j)
                }
            }
            self.s0 = s
            var h: UInt32 = 1
            for v in key {
                if v == 0 { continue }
                let nh = h &* UInt32(v)
                if nh == 0 || nh <= h { break }
                h = nh
            }
            self.base = h
        }

        private func segmentKey(_ segId: Int, _ seed: UInt8) -> UInt32 {
            if seed == 0 { return 0 }
            return UInt32(Double(base) / (Double(segId + 1) * Double(seed)) * 100.0)
        }

        func decrypt(_ data: [UInt8]) -> [UInt8] {
            var out = data
            let total = out.count
            guard n > 0, total > 0 else { return out }
            var s = s0
            var j = 0
            var k = 0
            var offset = 0
            var i = 0
            let first = 0x80
            let other = 0x1400

            while offset < first && i < total {
                let k1 = key[(offset) % n]
                let seg = Int(segmentKey(offset, k1)) % n
                out[i] ^= key[seg]
                i += 1
                offset += 1
            }

            while i < total {
                let segOff = offset % other
                let sid = offset / other
                let step = min(total - i, other - segOff)
                let seed = key[(sid & 0x1FF) % n]
                let discard = Int(segmentKey(sid, seed) & 0x1FF) + segOff
                s = s0
                j = 0
                k = 0
                for _ in 0..<discard {
                    j = (j + 1) % n
                    k = (Int(s[j]) + k) % n
                    s.swapAt(j, k)
                }
                for x in 0..<step {
                    j = (j + 1) % n
                    k = (Int(s[j]) + k) % n
                    s.swapAt(j, k)
                    out[i + x] ^= s[(Int(s[j]) + Int(s[k])) % n]
                }
                i += step
                offset += step
            }
            return out
        }
    }
}
