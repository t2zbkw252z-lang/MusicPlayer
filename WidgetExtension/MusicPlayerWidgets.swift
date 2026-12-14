import ActivityKit
import SwiftUI
import WidgetKit

/// 黑胶 Live Activity：锁屏横幅 + 灵动岛（展开/紧凑/最小）。
/// 无 App Group、无共享文件：歌名/进度走 ContentState，唱片图标现画。
@main
struct MusicPlayerWidgets: WidgetBundle {
    var body: some Widget {
        NowPlayingLiveActivity()
    }
}

private let accent = Color(red: 0.91, green: 0.24, blue: 0.43) // 树莓红（与 Theme.accent 深色版一致）

struct NowPlayingLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NowPlayingActivityAttributes.self) { context in
            LockScreenView(state: context.state)
                .activityBackgroundTint(Color.black.opacity(0.88))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VinylGlyph(size: 46)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.title)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(context.state.artist)
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.7))
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(accent)
                        .padding(.trailing, 4)
                        .accessibilityLabel(context.state.isPlaying ? "正在播放" : "已暂停")
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ProgressBar(state: context.state)
                        .padding(.horizontal, 4)
                        .padding(.top, 6)
                }
            } compactLeading: {
                VinylGlyph(size: 24)
            } compactTrailing: {
                Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(accent)
                    .accessibilityLabel(context.state.isPlaying ? "正在播放" : "已暂停")
            } minimal: {
                VinylGlyph(size: 24)
            }
            .keylineTint(accent)
        }
    }
}

// MARK: - 锁屏横幅

private struct LockScreenView: View {
    let state: NowPlayingActivityAttributes.ContentState

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 14) {
                VinylGlyph(size: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text(state.title)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(state.artist)
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: state.isPlaying ? "waveform" : "pause.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(accent)
                    .accessibilityLabel(state.isPlaying ? "正在播放" : "已暂停")
            }
            ProgressBar(state: state)
        }
        .padding(16)
    }
}

// MARK: - 进度（播放中 timerInterval 自行走字，不用频繁 update）

private struct ProgressBar: View {
    let state: NowPlayingActivityAttributes.ContentState

    var body: some View {
        if state.isPlaying, state.duration > 0 {
            let start = state.anchorDate.addingTimeInterval(-state.elapsed)
            let end = start.addingTimeInterval(state.duration)
            ProgressView(timerInterval: start...end, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.linear)
            .tint(accent)
        } else if state.duration > 0 {
            ProgressView(value: min(state.elapsed, state.duration), total: state.duration)
                .progressViewStyle(.linear)
                .tint(accent)
        } else {
            ProgressView(value: 0, total: 1)
                .progressViewStyle(.linear)
                .tint(accent)
        }
    }
}

// MARK: - 现画黑胶唱片（不依赖封面文件）

private struct VinylGlyph: View {
    var size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(white: 0.22), Color(white: 0.05)],
                        center: .center,
                        startRadius: size * 0.08,
                        endRadius: size * 0.52
                    )
                )
            ForEach([0.88, 0.74, 0.60], id: \.self) { ratio in
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
                    .frame(width: size * ratio, height: size * ratio)
            }
            Circle()
                .fill(accent)
                .frame(width: size * 0.36, height: size * 0.36)
            Circle()
                .fill(Color.black)
                .frame(width: size * 0.08, height: size * 0.08)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
