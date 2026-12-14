import Foundation

struct Track: Identifiable, Hashable, Codable, Sendable {
    enum Source: String, Codable, Sendable {
        case local, audius, jamendo, archive, qq, netease, kugou
    }

    var id: String
    var source: Source
    var title: String
    var artist: String
    var album: String?
    var duration: TimeInterval?
    var artworkURL: URL?
    var streamURL: URL?
    var localFileName: String?
    var archiveID: String?
    var qqSongMid: String?
    var qqMediaMid: String?
    var qqSongType: Int?
    var qqInterval: Int?
    var neteaseID: Int?
    var kugouHash: String?
    var kugouAlbumID: String?
    /// 同一首歌的其他音源，播放失败时自动依次尝试（不让用户选）
    var alternates: [Track]?

    init(
        id: String,
        source: Source,
        title: String,
        artist: String,
        album: String? = nil,
        duration: TimeInterval? = nil,
        artworkURL: URL? = nil,
        streamURL: URL? = nil,
        localFileName: String? = nil,
        archiveID: String? = nil,
        qqSongMid: String? = nil,
        qqMediaMid: String? = nil,
        qqSongType: Int? = nil,
        qqInterval: Int? = nil,
        neteaseID: Int? = nil,
        kugouHash: String? = nil,
        kugouAlbumID: String? = nil,
        alternates: [Track]? = nil
    ) {
        self.id = id
        self.source = source
        self.title = title
        self.artist = artist
        self.album = album
        self.duration = duration
        self.artworkURL = artworkURL
        self.streamURL = streamURL
        self.localFileName = localFileName
        self.archiveID = archiveID
        self.qqSongMid = qqSongMid
        self.qqMediaMid = qqMediaMid
        self.qqSongType = qqSongType
        self.qqInterval = qqInterval
        self.neteaseID = neteaseID
        self.kugouHash = kugouHash
        self.kugouAlbumID = kugouAlbumID
        self.alternates = alternates
    }

    var subtitle: String {
        artist.isEmpty ? sourceLabel : artist
    }

    var sourceLabel: String {
        switch source {
        case .local: return "本地"
        case .audius: return "Audius"
        case .jamendo: return "Jamendo"
        case .archive: return "Archive"
        case .qq: return "QQ 音乐"
        case .netease: return "网易云"
        case .kugou: return "酷狗"
        }
    }

    var durationText: String {
        let total = Int(duration ?? Double(qqInterval ?? 0))
        guard total > 0 else { return "--:--" }
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

struct AppError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}
