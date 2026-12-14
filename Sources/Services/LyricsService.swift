import Foundation

struct LyricLine: Identifiable, Equatable {
    var id: Int
    var time: TimeInterval
    var text: String
    var translation: String?
}

/// LRC 解析：[mm:ss.xx] 时间戳、一行多时间戳、[offset:] 偏移、元数据标签忽略，
/// 翻译按时间戳就近合并到原文行。
enum LRCParser {
    static func parse(_ lrc: String, translation: String? = nil) -> [LyricLine] {
        let raw = parseRaw(lrc)
        guard !raw.isEmpty else { return [] }
        let trans = translation.map { parseRaw($0) } ?? []

        var lines: [LyricLine] = []
        for (index, entry) in raw.enumerated() {
            var matched: String?
            if !trans.isEmpty {
                // 找时间最接近的翻译行（容差 0.6s），且不能与原文相同
                var best: (delta: Double, text: String)?
                for t in trans {
                    let delta = abs(t.time - entry.time)
                    if delta <= 0.6, best == nil || delta < best!.delta {
                        best = (delta, t.text)
                    }
                }
                if let text = best?.text, !text.isEmpty, text != entry.text, text != "//" {
                    matched = text
                }
            }
            lines.append(LyricLine(id: index, time: entry.time, text: entry.text, translation: matched))
        }
        return lines
    }

    /// 解析为 (时间, 文本) 列表，已按时间排序、去掉空行
    private static func parseRaw(_ lrc: String) -> [(time: TimeInterval, text: String)] {
        var offset: TimeInterval = 0
        var entries: [(time: TimeInterval, text: String)] = []
        let timeRegex = try? NSRegularExpression(pattern: #"\[(\d+):(\d+(?:\.\d+)?)\]"#)
        let offsetRegex = try? NSRegularExpression(pattern: #"\[offset:\s*([+-]?\d+)\]"#)

        for rawLine in lrc.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            let range = NSRange(line.startIndex..., in: line)

            if let offsetRegex,
               let m = offsetRegex.firstMatch(in: line, range: range),
               let r = Range(m.range(at: 1), in: line),
               let ms = Double(line[r]) {
                offset = ms / 1000
                continue
            }

            guard let timeRegex else { continue }
            let matches = timeRegex.matches(in: line, range: range)
            guard !matches.isEmpty else { continue } // 元数据标签 [ti:] 等直接跳过

            // 文本 = 去掉全部时间戳后的剩余部分
            var text = line
            for m in matches.reversed() {
                if let r = Range(m.range, in: text) {
                    text.removeSubrange(r)
                }
            }
            text = text.trimmingCharacters(in: .whitespaces)
            if text.isEmpty { continue }

            for m in matches {
                guard let minRange = Range(m.range(at: 1), in: line),
                      let secRange = Range(m.range(at: 2), in: line),
                      let minutes = Double(line[minRange]),
                      let seconds = Double(line[secRange]) else { continue }
                entries.append((time: minutes * 60 + seconds, text: text))
            }
        }

        if offset != 0 {
            entries = entries.map { (time: max(0, $0.time + offset), text: $0.text) }
        }
        return entries.sorted { $0.time < $1.time }
    }
}

/// 歌词获取：按音源分发（QQ songmid / 网易云 id+翻译 / 酷狗 hash 搜索下载），
/// 主音源没有就试 alternates；结果内存缓存。本地/免费源返回空（界面显示暂无歌词）。
@MainActor
final class LyricsService {
    static let shared = LyricsService()
    private init() {}

    private var cache: [String: [LyricLine]] = [:]

    func lyrics(for track: Track) async -> [LyricLine] {
        if let cached = cache[track.id] { return cached }
        let candidates = [track] + (track.alternates ?? [])
        var sawSuccess = false
        for candidate in candidates {
            do {
                if let lines = try await fetch(candidate) {
                    sawSuccess = true
                    if !lines.isEmpty {
                        cache[track.id] = lines
                        return lines
                    }
                }
            } catch {
                continue
            }
        }
        // 接口通了但确实没歌词才缓存空结果；纯网络失败不缓存，下次重试
        if sawSuccess { cache[track.id] = [] }
        return []
    }

    /// nil = 该音源不支持歌词；[] = 支持但这首没有
    private func fetch(_ track: Track) async throws -> [LyricLine]? {
        switch track.source {
        case .qq:
            guard let mid = track.qqSongMid else { return nil }
            let (lrc, trans) = try await QQMusicAPI.shared.lyrics(mid: mid)
            return LRCParser.parse(lrc, translation: trans)
        case .netease:
            guard let id = track.neteaseID else { return nil }
            let (lrc, trans) = try await NetEaseAPI.shared.lyrics(id: id)
            return LRCParser.parse(lrc, translation: trans)
        case .kugou:
            guard let hash = track.kugouHash else { return nil }
            let lrc = try await KugouAPI.shared.lyrics(hash: hash, duration: track.duration)
            return LRCParser.parse(lrc)
        case .local, .audius, .jamendo, .archive:
            return nil
        }
    }
}
