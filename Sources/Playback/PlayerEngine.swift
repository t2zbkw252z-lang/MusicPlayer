import AVFoundation
import MediaPlayer
import UIKit
import Combine

@MainActor
final class PlayerEngine: ObservableObject {
    enum RepeatMode: String, CaseIterable {
        case off, all, one
        var symbol: String {
            switch self {
            case .off: return "repeat"
            case .all: return "repeat"
            case .one: return "repeat.1"
            }
        }
        var title: String {
            switch self {
            case .off: return "不循环"
            case .all: return "列表循环"
            case .one: return "单曲循环"
            }
        }
    }

    @Published private(set) var current: Track?
    @Published private(set) var isPlaying = false
    @Published private(set) var isLoading = false
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var queue: [Track] = []
    @Published var shuffle = false
    @Published var repeatMode: RepeatMode = .all
    @Published var errorMessage: String?

    private let player = AVPlayer()
    private var injectors: [ObjectIdentifier: HeaderInjector] = [:]
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var index = 0
    private var loadTask: Task<Void, Never>?
    private var statusObserver: NSKeyValueObservation?
    private var fallbackTried = 0

    init() {
        configureAudioSession()
        configureRemoteCommands()
        player.actionAtItemEnd = .pause

        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }
                self.currentTime = time.seconds.isFinite ? max(0, time.seconds) : 0
                if let item = self.player.currentItem {
                    let d = item.duration.seconds
                    if d.isFinite && d > 0 { self.duration = d }
                }
                if self.isPlaying, let current = self.current {
                    ListeningStats.shared.addSeconds(0.5, track: current)
                }
                self.pushNowPlaying()
                self.syncLiveActivity(force: false)
            }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.handleEnded() }
        }
    }

    // MARK: - 队列控制

    func play(_ track: Track, in list: [Track]? = nil) {
        if let list, !list.isEmpty {
            var q = list
            if shuffle, q.count > 1 { q.shuffle() }
            if let i = q.firstIndex(of: track), i != 0 { q.swapAt(0, i) }
            queue = q
            index = q.firstIndex(of: track) ?? 0
        } else if let i = queue.firstIndex(of: track) {
            index = i
        } else {
            queue = [track]
            index = 0
        }
        load(track)
    }

    func playQueue(at i: Int) {
        guard queue.indices.contains(i) else { return }
        index = i
        load(queue[i])
    }

    func enqueue(_ track: Track) {
        queue.append(track)
        if current == nil { load(track) }
    }

    func removeFromQueue(at offsets: IndexSet) {
        for i in offsets.sorted(by: >) where queue.indices.contains(i) {
            queue.remove(at: i)
        }
        index = min(index, max(0, queue.count - 1))
    }

    // MARK: - 播放控制

    func toggle() {
        isPlaying ? pause() : resume()
    }

    func resume() {
        guard current != nil else { return }
        player.play()
        isPlaying = true
        pushNowPlaying()
        syncLiveActivity(force: true)
    }

    func pause() {
        player.pause()
        isPlaying = false
        pushNowPlaying()
        syncLiveActivity(force: true)
    }

    func next(auto: Bool = false) {
        guard !queue.isEmpty else { return }
        if index + 1 < queue.count {
            index += 1
            load(queue[index])
        } else if repeatMode == .all {
            index = 0
            load(queue[0])
        } else if auto {
            isPlaying = false
            player.pause()
            LiveActivityManager.shared.end()
        } else {
            index = 0
            load(queue[0])
        }
    }

    func previous() {
        guard !queue.isEmpty else { return }
        if currentTime > 4 {
            seek(to: 0)
            return
        }
        if index > 0 {
            index -= 1
        } else {
            index = queue.count - 1
        }
        load(queue[index])
    }

    func seek(to seconds: Double) {
        let target = max(0, seconds)
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600)) { _ in }
        currentTime = target
        pushNowPlaying()
        syncLiveActivity(force: true)
    }

    func toggleShuffle() {
        shuffle.toggle()
    }

    func cycleRepeat() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    // MARK: - 载入

    private func load(_ track: Track, isFallback: Bool = false) {
        loadTask?.cancel()
        if !isFallback { fallbackTried = 0 }
        current = track
        isLoading = true
        errorMessage = nil
        currentTime = 0
        duration = track.duration ?? 0
        syncLiveActivity(force: true)

        let quality = AppConfig.qqQuality

        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let source = try await StreamResolver.resolve(track, quality: quality)
                if Task.isCancelled { return }

                let item: AVPlayerItem
                switch source {
                case .local(let url):
                    item = AVPlayerItem(url: url)
                case .remote(let url, let headers):
                    if headers.isEmpty {
                        item = AVPlayerItem(url: url)
                    } else {
                        let asset = AVURLAsset(url: HeaderInjector.wrap(url))
                        let injector = HeaderInjector(headers: headers)
                        self.injectors[ObjectIdentifier(asset)] = injector
                        asset.resourceLoader.setDelegate(injector, queue: DispatchQueue(label: "musicplayer.media", qos: .userInitiated))
                        item = AVPlayerItem(asset: asset)
                    }
                }

                self.player.replaceCurrentItem(with: item)
                self.observeItemFailure(item, track: track)
                self.player.play()
                self.isPlaying = true
                ListeningStats.shared.recordPlay(track)
                self.isLoading = false
                self.pushNowPlaying()
                self.syncLiveActivity(force: true)
            } catch {
                self.isLoading = false
                self.errorMessage = error.localizedDescription
                LiveActivityManager.shared.end()
            }
        }
    }

    /// AVPlayer 实际播放失败时，自动换下一个音源（用户无感）
    private func observeItemFailure(_ item: AVPlayerItem, track: Track) {
        statusObserver?.invalidate()
        statusObserver = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            Task { @MainActor in
                guard let self, self.current?.id == track.id else { return }
                let alts = track.alternates ?? []
                if self.fallbackTried < alts.count {
                    var next = alts[self.fallbackTried]
                    self.fallbackTried += 1
                    next.alternates = Array(alts.dropFirst(self.fallbackTried))
                    // 保留展示信息
                    next.title = track.title
                    next.artist = track.artist
                    if next.artworkURL == nil { next.artworkURL = track.artworkURL }
                    self.load(next, isFallback: true)
                } else {
                    self.isPlaying = false
                    self.isLoading = false
                    self.errorMessage = "这首歌所有音源都播不了，换一首试试"
                    LiveActivityManager.shared.end()
                }
            }
        }
    }

    private func handleEnded() {
        switch repeatMode {
        case .one:
            seek(to: 0)
            player.play()
            isPlaying = true
        case .all:
            next(auto: true)
        case .off:
            next(auto: true)
        }
    }

    private func syncLiveActivity(force: Bool) {
        LiveActivityManager.shared.sync(
            track: current,
            isPlaying: isPlaying,
            elapsed: currentTime,
            duration: duration,
            force: force
        )
    }

    // MARK: - 系统集成

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            errorMessage = "音频会话初始化失败：\(error.localizedDescription)"
        }
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.nextTrackCommand.isEnabled = true
        center.previousTrackCommand.isEnabled = true
        center.changePlaybackPositionCommand.isEnabled = true

        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let e = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(to: e.positionTime) }
            return .success
        }
    }

    private func pushNowPlaying() {
        guard let track = current else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
        ]
        if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
        if let album = track.album { info[MPMediaItemPropertyAlbumTitle] = album }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        if isPlaying {
            UIApplication.shared.beginReceivingRemoteControlEvents()
        }
    }
}
