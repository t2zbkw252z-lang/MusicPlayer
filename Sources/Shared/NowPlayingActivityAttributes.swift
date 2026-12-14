import ActivityKit
import Foundation

/// 灵动岛 / 锁屏 Live Activity 的共享模型（App 与 Widget 扩展各编译一份）。
/// 小白签名免费证书签不了 App Group，所以不共享容器、不传封面文件，
/// 歌名/歌手/播放状态/进度全部走 ContentState，图标在扩展里现画黑胶。
struct NowPlayingActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var artist: String
        var isPlaying: Bool
        /// anchorDate 时刻的已播秒数；播放中扩展据此推 timerInterval 自行走进度
        var elapsed: Double
        var duration: Double
        var anchorDate: Date
    }

    var appName: String = "黑胶"
}
