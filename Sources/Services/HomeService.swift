import Foundation

/// 首页数据：全部免登录接口（网易云推荐歌单/热歌榜/新歌速递、QQ 热歌榜、酷狗 TOP500）。
/// 每块独立加载、独立失败；上次成功结果落盘缓存，重开先渲染缓存再刷新。
enum HomeService {
    struct Payload: Codable {
        var playlists: [Playlist] = []
        var hot: [Track] = []
        var newSongs: [Track] = []
        var qqHot: [Track] = []
        var kugouTop: [Track] = []
        var savedAt: Date = Date()
    }

    // MARK: - 各区块取数

    static func fetchPlaylists() async throws -> [Playlist] {
        try await NetEaseAPI.shared.personalizedPlaylists(limit: 12)
    }

    static func fetchHot() async throws -> [Track] {
        // 网易云热歌榜
        let (_, tracks) = try await NetEaseAPI.shared.playlistDetail(id: 3778678, limit: 30)
        guard !tracks.isEmpty else { throw AppError("热歌榜为空") }
        return tracks
    }

    static func fetchNewSongs() async throws -> [Track] {
        let tracks = try await NetEaseAPI.shared.newSongs(limit: 24)
        guard !tracks.isEmpty else { throw AppError("新歌速递为空") }
        return tracks
    }

    static func fetchQQHot() async throws -> [Track] {
        let tracks = try await QQMusicAPI.shared.toplist(topId: 26, limit: 30)
        guard !tracks.isEmpty else { throw AppError("QQ 热歌榜为空") }
        return tracks
    }

    static func fetchKugouTop() async throws -> [Track] {
        let tracks = try await KugouAPI.shared.chart(rankID: 8888, limit: 30)
        guard !tracks.isEmpty else { throw AppError("酷狗 TOP500 为空") }
        return tracks
    }

    // MARK: - 缓存（Caches/home-cache.json）

    private static var cacheURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("home-cache.json")
    }

    static func loadCache() -> Payload? {
        guard let url = cacheURL,
              let data = try? Data(contentsOf: url),
              let payload = try? JSONDecoder().decode(Payload.self, from: data) else {
            return nil
        }
        return payload
    }

    static func saveCache(_ payload: Payload) {
        guard let url = cacheURL,
              let data = try? JSONEncoder().encode(payload) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
