import Foundation

/// Audius：完全免费、无需 key。节点列表从 api.audius.co 动态取。
final class AudiusClient {
    static let shared = AudiusClient()
    private let appName = "MusicPlayerIOS"
    private var hosts: [String] = []

    private func host() async throws -> String {
        if let h = hosts.randomElement() { return h }
        guard let url = URL(string: "https://api.audius.co") else { throw AppError("Audius 地址异常") }
        let (data, _) = try await URLSession.shared.data(from: url)
        struct NodeList: Decodable { let data: [String] }
        let nodes = try JSONDecoder().decode(NodeList.self, from: data)
        guard !nodes.data.isEmpty else { throw AppError("Audius 节点列表为空") }
        hosts = nodes.data
        return nodes.data.randomElement()!
    }

    func search(_ query: String) async throws -> [Track] {
        let h = try await host()
        var comp = URLComponents(string: h + "/v1/tracks/search")
        comp?.queryItems = [
            .init(name: "query", value: query),
            .init(name: "app_name", value: appName),
            .init(name: "limit", value: "30"),
        ]
        guard let url = comp?.url else { throw AppError("Audius 搜索地址异常") }
        return try await load(url, host: h)
    }

    func trending() async throws -> [Track] {
        let h = try await host()
        var comp = URLComponents(string: h + "/v1/tracks/trending")
        comp?.queryItems = [
            .init(name: "app_name", value: appName),
            .init(name: "limit", value: "30"),
        ]
        guard let url = comp?.url else { throw AppError("Audius 热门地址异常") }
        return try await load(url, host: h)
    }

    private struct Response: Decodable {
        let data: [Item]
    }

    private struct Item: Decodable {
        let id: String?
        let title: String?
        let duration: Int?
        let user: User?
        let artwork: Artwork?

        struct User: Decodable {
            let name: String?
            let handle: String?
        }

        struct Artwork: Decodable {
            let small: String?
            let large: String?

            enum CodingKeys: String, CodingKey {
                case small = "150x150"
                case large = "480x480"
            }
        }
    }

    private func load(_ url: URL, host: String) async throws -> [Track] {
        let (data, _) = try await URLSession.shared.data(from: url)
        let decoded = try JSONDecoder().decode(Response.self, from: data)
        return decoded.data.compactMap { item in
            guard let id = item.id, let title = item.title else { return nil }
            let stream = "\(host)/v1/tracks/\(id)/stream?app_name=\(appName)"
            return Track(
                id: "audius:" + id,
                source: .audius,
                title: title,
                artist: item.user?.name ?? item.user?.handle ?? "Audius",
                duration: item.duration.map(TimeInterval.init),
                artworkURL: item.artwork?.large.flatMap(URL.init(string:)),
                streamURL: URL(string: stream)
            )
        }
    }
}
