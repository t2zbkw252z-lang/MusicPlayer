import Foundation

/// 「我喜欢的」：本地持久化收藏，与音源无关（存整首 Track，含 alternates）。
final class Favorites: ObservableObject {
    static let shared = Favorites()

    @Published private(set) var tracks: [Track] = []

    private let key = "favorites.tracks.v1"

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let list = try? JSONDecoder().decode([Track].self, from: data) {
            tracks = list
        }
    }

    var count: Int { tracks.count }

    func contains(_ track: Track?) -> Bool {
        guard let track else { return false }
        return tracks.contains { $0.id == track.id }
    }

    /// 返回切换后的状态（true = 已喜欢）
    @discardableResult
    func toggle(_ track: Track) -> Bool {
        if let i = tracks.firstIndex(where: { $0.id == track.id }) {
            tracks.remove(at: i)
            save()
            return false
        }
        tracks.insert(track, at: 0)
        save()
        return true
    }

    private func save() {
        if let data = try? JSONEncoder().encode(tracks) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
