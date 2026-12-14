import Foundation
import Combine

/// 听歌统计：播放次数 + 累计时长，按歌曲/歌手汇总，JSON 存 Documents。
@MainActor
final class ListeningStats: ObservableObject {
    static let shared = ListeningStats()

    struct Entry: Codable {
        var title: String
        var artist: String
        var source: String
        var plays: Int
        var seconds: Double
        var lastPlayed: Date
    }

    @Published private(set) var entries: [String: Entry] = [:]
    @Published private(set) var totalSeconds: Double = 0
    @Published private(set) var todaySeconds: Double = 0
    @Published private(set) var totalPlays: Int = 0
    /// 按日 × 来源的聆听秒数（"yyyy-MM-dd" → 来源 → 秒），统计页柱状图用。
    /// 从加入此字段起真实累积；旧数据只有今日秒数可种子导入，不造历史。
    @Published private(set) var dailySeconds: [String: [String: Double]] = [:]

    private var todayKey: String = ""
    private var lastSave = Date.distantPast

    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("listening-stats.json")
    }

    private struct Snapshot: Codable {
        var entries: [String: Entry]
        var totalSeconds: Double
        var todaySeconds: Double
        var todayKey: String
        var totalPlays: Int
        var dailySeconds: [String: [String: Double]]?
    }

    private init() {
        load()
    }

    // MARK: - 记录

    func recordPlay(_ track: Track) {
        rollDayIfNeeded()
        var entry = entries[track.id] ?? Entry(
            title: track.title, artist: track.artist,
            source: track.sourceLabel, plays: 0, seconds: 0, lastPlayed: Date()
        )
        entry.title = track.title
        entry.artist = track.artist
        entry.plays += 1
        entry.lastPlayed = Date()
        entries[track.id] = entry
        totalPlays += 1
        save(force: true)
    }

    func addSeconds(_ seconds: Double, track: Track) {
        guard seconds > 0, seconds < 5 else { return }
        rollDayIfNeeded()
        totalSeconds += seconds
        todaySeconds += seconds
        dailySeconds[todayKey, default: [:]][track.sourceLabel, default: 0] += seconds
        if var entry = entries[track.id] {
            entry.seconds += seconds
            entries[track.id] = entry
        }
        save(force: false)
    }

    func reset() {
        entries = [:]
        totalSeconds = 0
        todaySeconds = 0
        totalPlays = 0
        dailySeconds = [:]
        save(force: true)
    }

    // MARK: - 汇总

    var topTracks: [Entry] {
        entries.values
            .sorted { $0.seconds > $1.seconds }
            .prefix(10)
            .map { $0 }
    }

    var topArtists: [(artist: String, seconds: Double, plays: Int)] {
        var byArtist: [String: (seconds: Double, plays: Int)] = [:]
        for entry in entries.values where !entry.artist.isEmpty {
            var agg = byArtist[entry.artist] ?? (0, 0)
            agg.seconds += entry.seconds
            agg.plays += entry.plays
            byArtist[entry.artist] = agg
        }
        return byArtist
            .map { (artist: $0.key, seconds: $0.value.seconds, plays: $0.value.plays) }
            .sorted { $0.seconds > $1.seconds }
            .prefix(8)
            .map { $0 }
    }

    // MARK: - 持久化

    private func rollDayIfNeeded() {
        let key = Self.dayKey(Date())
        if key != todayKey {
            todayKey = key
            todaySeconds = 0
        }
    }

    static func dayKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    private func load() {
        todayKey = Self.dayKey(Date())
        guard let data = try? Data(contentsOf: fileURL),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        entries = snap.entries
        totalSeconds = snap.totalSeconds
        totalPlays = snap.totalPlays
        if snap.todayKey == todayKey {
            todaySeconds = snap.todaySeconds
        }
        dailySeconds = snap.dailySeconds ?? [:]
        // 旧存档没有按日记录：把已知的今日秒数种子导入今天，
        // 来源未知记「其他」；过去的日子保持真实空白，不造数据。
        if dailySeconds.isEmpty, todaySeconds > 0 {
            dailySeconds[todayKey] = ["其他": todaySeconds]
        }
    }

    private func save(force: Bool) {
        let now = Date()
        guard force || now.timeIntervalSince(lastSave) > 10 else { return }
        lastSave = now
        let snap = Snapshot(
            entries: entries, totalSeconds: totalSeconds,
            todaySeconds: todaySeconds, todayKey: todayKey, totalPlays: totalPlays,
            dailySeconds: dailySeconds
        )
        if let data = try? JSONEncoder().encode(snap) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
