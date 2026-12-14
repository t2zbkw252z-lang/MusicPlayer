import ActivityKit
import Foundation

/// 灵动岛 Live Activity 管理：切歌/播放/暂停/seek 立即同步，
/// 周期同步节流到 10 秒一次（ActivityKit 预算友好）。
/// 系统里关了 Live Activity 就整体 no-op，App 行为与以前完全一致。
@MainActor
final class LiveActivityManager {
    static let shared = LiveActivityManager()
    private init() {}

    private var activity: Activity<NowPlayingActivityAttributes>?
    private var lastTrackID: String?
    private var lastUpdate: Date = .distantPast

    func sync(track: Track?, isPlaying: Bool, elapsed: Double, duration: Double, force: Bool = false) {
        guard let track else {
            end()
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let now = Date()
        let trackChanged = track.id != lastTrackID
        if !force, !trackChanged, now.timeIntervalSince(lastUpdate) < 10 {
            return
        }
        lastTrackID = track.id
        lastUpdate = now

        let state = NowPlayingActivityAttributes.ContentState(
            title: track.title,
            artist: track.subtitle,
            isPlaying: isPlaying,
            elapsed: max(0, elapsed),
            duration: max(0, duration),
            anchorDate: now
        )
        let staleDate: Date? = (isPlaying && duration > elapsed)
            ? now.addingTimeInterval(duration - elapsed + 60)
            : nil
        let content = ActivityContent(state: state, staleDate: staleDate)

        if let current = activeActivity() {
            Task { await current.update(content) }
        } else {
            do {
                activity = try Activity.request(
                    attributes: NowPlayingActivityAttributes(),
                    content: content,
                    pushType: nil
                )
            } catch {
                // 用户关了/系统拒绝：静默，播放不受影响
                activity = nil
            }
        }
    }

    func end() {
        lastTrackID = nil
        guard let current = activeActivity() else {
            activity = nil
            return
        }
        activity = nil
        let finalState = current.content.state
        Task {
            await current.end(
                ActivityContent(state: finalState, staleDate: nil),
                dismissalPolicy: .immediate
            )
        }
    }

    /// 用户可能在锁屏把活动划掉：引用失效时从系统列表里找回还活着的那个
    private func activeActivity() -> Activity<NowPlayingActivityAttributes>? {
        if let activity, activity.activityState == .active {
            return activity
        }
        let found = Activity<NowPlayingActivityAttributes>.activities
            .first { $0.activityState == .active }
        activity = found
        return found
    }
}
