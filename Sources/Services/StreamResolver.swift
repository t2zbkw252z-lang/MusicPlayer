import Foundation

enum StreamResolver {
    /// 解析播放地址：主音源失败自动依次试 alternates，用户无感
    static func resolve(_ track: Track, quality: QQQuality) async throws -> StreamSource {
        var lastError: Error?
        for candidate in [track] + (track.alternates ?? []) {
            do {
                return try await resolveOne(candidate, quality: quality)
            } catch {
                lastError = error
                continue
            }
        }
        throw lastError ?? AppError("所有音源都播不了这首歌")
    }

    private static func resolveOne(_ track: Track, quality: QQQuality) async throws -> StreamSource {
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

        case .netease:
            guard let id = track.neteaseID else { throw AppError("网易云歌曲 id 缺失") }
            let url = try await NetEaseAPI.shared.playURL(id: id)
            return .remote(url, headers: ["Referer": "https://music.163.com/"])

        case .kugou:
            guard let hash = track.kugouHash else { throw AppError("酷狗歌曲 hash 缺失") }
            let url = try await KugouAPI.shared.playURL(hash: hash, albumID: track.kugouAlbumID)
            return .remote(url, headers: ["Referer": "https://www.kugou.com/"])
        }
    }
}
