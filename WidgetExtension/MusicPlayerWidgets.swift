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

// Fathom Veil（扩展不能共享 DesignTokens，色值与 DESIGN.md 同步手抄）
private let fvTabBar = Color(red: 0x20 / 255, green: 0x42 / 255, blue: 0x7F / 255)
private let fvNavy = Color(red: 0x12 / 255, green: 0x30 / 255, blue: 0x5F / 255)
private let fvIce = Color(red: 0xD7 / 255, green: 0xF0 / 255, blue: 0xFF / 255)

struct NowPlayingLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NowPlayingActivityAttributes.self) { context in
            LockScreenView(state: context.state)
                .activityBackgroundTint(fvTabBar)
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
                            .font(.system(size: 16, weight: .medium, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(context.state.artist)
                            .font(.system(size: 13, design: .rounded))
                            .foregroundStyle(.white.opacity(0.76))
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color.white)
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
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.white)
                    .accessibilityLabel(context.state.isPlaying ? "正在播放" : "已暂停")
            } minimal: {
                VinylGlyph(size: 24)
            }
            .keylineTint(Color.white.opacity(0.35))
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
                        .font(.system(size: 17, weight: .medium, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(state.artist)
                        .font(.system(size: 14, design: .rounded))
                        .foregroundStyle(.white.opacity(0.76))
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: state.isPlaying ? "waveform" : "pause.fill")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color.white)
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
            .tint(Color.white)
        } else if state.duration > 0 {
            ProgressView(value: min(state.elapsed, state.duration), total: state.duration)
                .progressViewStyle(.linear)
                .tint(Color.white)
        } else {
            ProgressView(value: 0, total: 1)
                .progressViewStyle(.linear)
                .tint(Color.white)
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
                .fill(fvNavy)
                .frame(width: size * 0.36, height: size * 0.36)
                .overlay(Circle().stroke(fvIce.opacity(0.4), lineWidth: 1))
            Circle()
                .fill(fvTabBar)
                .frame(width: size * 0.08, height: size * 0.08)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
