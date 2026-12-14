import Foundation

/// 歌单（首页推荐 / 榜单详情用）。曲目列表按需再拉，不存在模型里。
struct Playlist: Identifiable, Hashable, Codable {
    enum Source: String, Codable {
        case netease, qq, kugou
    }

    var id: String
    var source: Source
    var title: String
    var subtitle: String?
    var artworkURL: URL?
    var playCount: Int?
    var trackCount: Int?
    var neteaseID: Int?
    var qqDisstid: String?

    var sourceLabel: String {
        switch source {
        case .netease: return "网易云"
        case .qq: return "QQ 音乐"
        case .kugou: return "酷狗"
        }
    }

    /// 12345 → 1.2万，123456789 → 1.2亿
    var playCountText: String? {
        guard let playCount, playCount > 0 else { return nil }
        if playCount >= 100_000_000 {
            return String(format: "%.1f亿", Double(playCount) / 100_000_000)
        }
        if playCount >= 10_000 {
            return String(format: "%.1f万", Double(playCount) / 10_000)
        }
        return "\(playCount)"
    }
}
