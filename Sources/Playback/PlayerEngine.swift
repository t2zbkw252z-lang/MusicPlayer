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

    /// 统一播放顺序（排序）：由 shuffle + repeatMode 派生，同一状态源，
    /// 播放页模式钮与队列页随机/循环钮永远同步。
    enum PlayMode: CaseIterable {
        case listLoop, shuffle, singleLoop, sequential
        var title: String {
            switch self {
            case .listLoop: return "列表循环"
            case .shuffle: return "随机"
            case .singleLoop: return "单曲循环"
            case .sequential: return "顺序播放"
            }
        }
        var shortTitle: String {
            switch self {
            case .listLoop: return "列表"
            case .shuffle: return "随机"
            case .singleLoop: return "单曲"
            case .sequential: return "顺序"
            }
        }
        var symbol: String {
            switch self {
            case .listLoop: return "repeat"
            case .shuffle: return "shuffle"
            case .singleLoop: return "repeat.1"
            case .sequential: return "arrow.right"
            }
        }
    }

    var playMode: PlayMode {
        if shuffle { return .shuffle }
        switch repeatMode {
        case .all: return .listLoop
        case .one: return .singleLoop
        case .off: return .sequential
        }
    }

    /// 列表循环 → 随机 → 单曲循环 → 顺序播放 → 列表循环
    func cyclePlayMode() {
        switch playMode {
        case .listLoop:
            shuffle = true
            repeatMode = .all
        case .shuffle:
            shuffle = false
            repeatMode = .one
        case .singleLoop:
            shuffle = false
            repeatMode = .off
        case .sequential:
            shuffle = false
            repeatMode = .all
        }
    }
    @Published var errorMessage: String?
    /// 跨平台换源成功后的轻提示（小字展示，不弹窗打断）
    @Published private(set) var sourceNotice: String?

    private let player = AVPlayer()
    private var injectors: [ObjectIdentifier: HeaderInjector] = [:]
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var index = 0
    private var loadTask: Task<Void, Never>?
    private var statusObserver: NSKeyValueObservation?
    private var durationObserver: NSKeyValueObservation?
    /// 当前曲目真正装入播放器的 item；取址期间旧 item 的时间/时长
    /// 不得串到新曲目上（进度 0:00 不动、总时长显示上一首的根因）
    private var activeItemID: ObjectIdentifier?
    /// 队列连播时连续自动跳过的首数，防止整队播不了时无限循环
    private var autoSkipAttempts = 0
    /// 地址已拿到但 AVPlayer 实际播放失败时，换候选重试的次数
    private var playbackRetryCount = 0
    /// 当前曲目已实际尝试播放的候选 id，重试时排除
    private var triedCandidateIDs: Set<String> = []

    private enum LoadReason {
        case explicit
        case autoSkip
        case playbackRetry
    }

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
                // 只认当前曲目的 item：换歌取址期间旧 item 还在播放器里，
                // 它的 currentTime/duration 不能写到新曲目上
                guard let item = self.player.currentItem,
                      ObjectIdentifier(item) == self.activeItemID else { return }
                self.currentTime = time.seconds.isFinite ? max(0, time.seconds) : 0
                let d = item.duration.seconds
                if d.isFinite && d > 0 { self.duration = d }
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
            // 队列就是当前列表、顺序与列表一致，从点的那首开始播。
            // （旧逻辑把所点曲目与队首 swapAt，队列顺序被打乱。）
            var q = list
            let i = q.firstIndex(of: track) ?? 0
            if shuffle, i + 1 < q.count {
                // 随机只打乱所点曲目之后的部分，当前曲与已播顺序不动
                // （i 为最后一首时尾部为空，PartialRange 切片会陷阱，必须守卫）
                let tail = Array(q[(i + 1)...]).shuffled()
                q = Array(q[...i]) + tail
            }
            queue = q
            index = i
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

    private func load(_ track: Track, reason: LoadReason = .explicit) {
        loadTask?.cancel()
        statusObserver?.invalidate()
        statusObserver = nil
        switch reason {
        case .explicit:
            autoSkipAttempts = 0
            playbackRetryCount = 0
            triedCandidateIDs = []
        case .autoSkip:
            playbackRetryCount = 0
            triedCandidateIDs = []
        case .playbackRetry:
            break
        }
        current = track
        isLoading = true
        errorMessage = nil
        sourceNotice = nil
        currentTime = 0
        duration = track.duration ?? 0
        // 点歌即停旧歌：取址/换源期间不让旧 item 继续播，
        // 也不让它的进度串到新曲目
        player.pause()
        isPlaying = false
        activeItemID = nil
        durationObserver?.invalidate()
        durationObserver = nil
        syncLiveActivity(force: true)

        let quality = AppConfig.qqQuality
        let excludedCandidateIDs = triedCandidateIDs

        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let resolved = try await StreamResolver.resolve(
                    track,
                    quality: quality,
                    excluding: excludedCandidateIDs
                )
                if Task.isCancelled { return }
                self.triedCandidateIDs.insert(resolved.candidate.id)
                self.sourceNotice = resolved.switchedSource ? "已换源播放" : nil
                // 总时长先用实际播放版本（换源候选）的时长，
                // 流的真实 duration 到位后再由 KVO/异步加载校正
                if let d = resolved.candidate.duration, d > 0 {
                    self.duration = d
                }

                let item: AVPlayerItem
                switch resolved.source {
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
                self.activeItemID = ObjectIdentifier(item)
                self.observeItemFailure(item, track: track)
                self.observeItemDuration(item, track: track)
                self.player.play()
                self.isPlaying = true
                ListeningStats.shared.recordPlay(track)
                self.isLoading = false
                self.pushNowPlaying()
                self.syncLiveActivity(force: true)
            } catch {
                if Task.isCancelled || error is CancellationError { return }
                self.handleLoadFailure(track)
            }
        }
    }

    /// AVPlayer 实际播放失败时，排除刚失败的候选，重新降质/换源（用户无感）。
    /// 展示信息始终保留用户点选的原曲，不换歌名/歌手/封面。
    private func observeItemFailure(_ item: AVPlayerItem, track: Track) {
        statusObserver?.invalidate()
        statusObserver = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            Task { @MainActor in
                guard let self, self.current?.id == track.id else { return }
                if self.playbackRetryCount < 3 {
                    self.playbackRetryCount += 1
                    self.isPlaying = false
                    self.load(track, reason: .playbackRetry)
                } else {
                    self.handleLoadFailure(track)
                }
            }
        }
    }

    /// 总时长以实际播放流为准：item.duration 一开始常为 indefinite，
    /// 元数据时长又可能与流不一致（显示 -5:16 后跳 -4:52 的根因）。
    /// KVO 盯 duration 变化 + 主动异步加载 asset duration，双通道校正。
    private func observeItemDuration(_ item: AVPlayerItem, track: Track) {
        durationObserver?.invalidate()
        durationObserver = item.observe(
            \.duration, options: [.initial, .new]
        ) { [weak self] (observed: AVPlayerItem, _: NSKeyValueObservedChange<CMTime>) in
            let d: Double = observed.duration.seconds
            guard d.isFinite, d > 0 else { return }
            Task { @MainActor in
                guard let self, self.current?.id == track.id,
                      ObjectIdentifier(observed) == self.activeItemID else { return }
                if abs(self.duration - d) > 0.5 {
                    self.duration = d
                    self.pushNowPlaying()
                    self.syncLiveActivity(force: true)
                }
            }
        }
        let asset = item.asset
        Task { [weak self] in
            guard let loaded: CMTime = try? await asset.load(.duration) else { return }
            let d: Double = loaded.seconds
            guard d.isFinite, d > 0 else { return }
            await MainActor.run {
                guard let self, self.current?.id == track.id,
                      ObjectIdentifier(item) == self.activeItemID else { return }
                if abs(self.duration - d) > 0.5 {
                    self.duration = d
                    self.pushNowPlaying()
                    self.syncLiveActivity(force: true)
                }
            }
        }
    }

    /// 降质与跨平台换源都失败后：队列里还有歌就自动跳下一首，
    /// 不卡住弹窗；整队都播不了或只有一首时才提示。
    private func handleLoadFailure(_ track: Track) {
        guard current?.id == track.id else { return }
        isPlaying = false

        if queue.count > 1, autoSkipAttempts < queue.count - 1 {
            if index + 1 < queue.count {
                index += 1
            } else if repeatMode == .all {
                index = 0
            } else {
                showUnavailableMessage()
                return
            }
            autoSkipAttempts += 1
            load(queue[index], reason: .autoSkip)
            return
        }

        showUnavailableMessage()
    }

    private func showUnavailableMessage() {
        isPlaying = false
        isLoading = false
        sourceNotice = nil
        errorMessage = "这首歌各平台都需会员/无版权，换一首试试"
        LiveActivityManager.shared.end()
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
