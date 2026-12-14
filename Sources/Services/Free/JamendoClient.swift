import Foundation

/// Jamendo：免费曲库，需要免费注册的 client_id（填在设置里）
final class JamendoClient {
    static let shared = JamendoClient()

    private var clientID: String {
        AppConfig.jamendoClientID.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func search(_ query: String) async throws -> [Track] {
        var items: [URLQueryItem] = [
            .init(name: "format", value: "json"),
            .init(name: "limit", value: "30"),
            .init(name: "audioformat", value: "mp32"),
            .init(name: "search", value: query),
        ]
        items.append(.init(name: "client_id", value: try requireClientID()))
        return try await request(items)
    }

    func popular() async throws -> [Track] {
        var items: [URLQueryItem] = [
            .init(name: "format", value: "json"),
            .init(name: "limit", value: "30"),
            .init(name: "audioformat", value: "mp32"),
            .init(name: "order", value: "popularity_total"),
        ]
        items.append(.init(name: "client_id", value: try requireClientID()))
        return try await request(items)
    }

    private func requireClientID() throws -> String {
        guard !clientID.isEmpty else {
            throw AppError("先到 developer.jamendo.com 免费注册，把 client_id 填进「设置」")
        }
        return clientID
    }

    private struct Response: Decodable {
        let results: [Item]
    }

    private struct Item: Decodable {
        let id: String
        let name: String
        let artistName: String?
        let albumName: String?
        let duration: Int?
        let image: String?
        let audio: String?

        enum CodingKeys: String, CodingKey {
            case id, name, duration, image, audio
            case artistName = "artist_name"
            case albumName = "album_name"
        }
    }

    private func request(_ items: [URLQueryItem]) async throws -> [Track] {
        var comp = URLComponents(string: "https://api.jamendo.com/v3.0/tracks/")
        comp?.queryItems = items
        guard let url = comp?.url else { throw AppError("Jamendo 地址异常") }
        let (data, _) = try await URLSession.shared.data(from: url)
        let decoded = try JSONDecoder().decode(Response.self, from: data)
        return decoded.results.compactMap { item in
            guard let audio = item.audio, let stream = URL(string: audio) else { return nil }
            return Track(
                id: "jamendo:" + item.id,
                source: .jamendo,
                title: item.name,
                artist: item.artistName ?? "Jamendo",
                album: item.albumName,
                duration: item.duration.map(TimeInterval.init),
                artworkURL: item.image.flatMap(URL.init(string:)),
                streamURL: stream
            )
        }
    }
}
