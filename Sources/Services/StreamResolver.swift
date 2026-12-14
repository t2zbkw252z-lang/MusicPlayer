import Foundation

enum StreamResolver {
    static func resolve(_ track: Track, quality: QQQuality) async throws -> StreamSource {
        switch track.source {
        case .local:
            guard let name = track.localFileName,
                  let url = LocalLibrary.shared.url(for: name) else {
                throw AppError("本地文件已不存在")
            }
            return .local(url)

        case .audius, .jamendo:
            guard let url = track.streamURL else { throw AppError("缺少音频地址") }
            return .remote(url, headers: [:])

        case .archive:
            let url = try await ArchiveClient.shared.audioURL(for: track)
            return .remote(url, headers: [:])

        case .qq:
            return try await QQMediaLoader.shared.resolve(track: track, quality: quality)
        }
    }
}
