import Foundation
import Combine
import AVFoundation

/// 本地曲库：文件 App / iTunes 共享目录里的音频，落在 Documents/Music
final class LocalLibrary: ObservableObject {
    static let shared = LocalLibrary()

    @Published private(set) var tracks: [Track] = []
    @Published var lastError: String?

    private let fm = FileManager.default

    var musicDir: URL {
        let base = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Music", isDirectory: true)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private static let supported: Set<String> = [
        "mp3", "m4a", "aac", "flac", "wav", "aif", "aiff", "caf", "ogg", "opus",
    ]

    private init() {
        refresh()
    }

    func refresh() {
        var out: [Track] = []
        if let items = try? fm.contentsOfDirectory(
            at: musicDir,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) {
            for url in items.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                guard Self.supported.contains(url.pathExtension.lowercased()) else { continue }
                let name = url.deletingPathExtension().lastPathComponent
                out.append(
                    Track(
                        id: "local:" + url.lastPathComponent,
                        source: .local,
                        title: name,
                        artist: "本地文件",
                        duration: Self.duration(of: url),
                        localFileName: url.lastPathComponent
                    )
                )
            }
        }
        tracks = out
    }

    func url(for fileName: String) -> URL? {
        let u = musicDir.appendingPathComponent(fileName)
        return fm.fileExists(atPath: u.path) ? u : nil
    }

    @discardableResult
    func importFiles(_ urls: [URL]) -> Int {
        var count = 0
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let dest = musicDir.appendingPathComponent(url.lastPathComponent)
            do {
                if fm.fileExists(atPath: dest.path) { try fm.removeItem(at: dest) }
                try fm.copyItem(at: url, to: dest)
                count += 1
            } catch {
                lastError = "导入 \(url.lastPathComponent) 失败：\(error.localizedDescription)"
            }
        }
        refresh()
        return count
    }

    func delete(_ track: Track) {
        guard let name = track.localFileName else { return }
        if let u = url(for: name) { try? fm.removeItem(at: u) }
        refresh()
    }

    private static func duration(of url: URL) -> TimeInterval? {
        let asset = AVURLAsset(url: url)
        let seconds = asset.duration.seconds
        return seconds.isFinite && seconds > 0 ? seconds : nil
    }
}
