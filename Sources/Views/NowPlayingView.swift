import SwiftUI

struct NowPlayingView: View {
    @EnvironmentObject private var player: PlayerEngine
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @ObservedObject private var favorites = Favorites.shared
    @State private var dragging: Double? = nil
    @State private var countUp = true
    @State private var showLyrics = false
    @State private var lyricLines: [LyricLine] = []
    @State private var lyricsLoading = false
    @State private var glowColor: Color? = nil

    /// 氛围沉浸：有封面且未开降低透明度时，背景是封面模糊+深罩，文字切白色
    private var immersive: Bool {
        player.current?.artworkURL != nil && !reduceTransparency
    }
    private var primaryText: Color { immersive ? .white : Theme.ink }
    private var secondaryText: Color { immersive ? .white.opacity(0.75) : Theme.ink2 }
    private var chipBackground: Color { immersive ? .white.opacity(0.16) : Theme.panelRaised }
    private var chipStroke: Color { immersive ? .white.opacity(0.22) : Theme.hairline }

    @ScaledMetric(relativeTo: .title2) private var titleSize: CGFloat = 24
    @ScaledMetric(relativeTo: .subheadline) private var subtitleSize: CGFloat = 14
    @ScaledMetric(relativeTo: .subheadline) private var likesSize: CGFloat = 14.5
    @ScaledMetric(relativeTo: .caption) private var timeSize: CGFloat = 12

    var body: some View {
        GeometryReader { geo in
            // 唱片直径：宽的 82% 与高的 42% 取小——SE 到 Pro Max 都严丝合缝，
            // 小屏不溢出、大屏不空荡；光晕/唱针/舞台高全部按直径比例派生。
            let disc = min(geo.size.width * 0.82, geo.size.height * 0.42)

            ZStack {
                AmbientBackground(
                    artworkURL: player.current?.artworkURL,
                    trackID: player.current?.id
                )

                VStack(spacing: 0) {
                    Capsule()
                        .fill(immersive ? Color.white.opacity(0.5) : Theme.ink3.opacity(0.5))
                        .frame(width: 40, height: 5)
                        .padding(.top, 10)

                    Spacer(minLength: 8)

                    stage(disc: disc)

                    Spacer(minLength: 8)

                    VStack(spacing: 7) {
                        Text(player.current?.title ?? "未在播放")
                            .font(.system(size: titleSize, weight: .bold, design: .rounded))
                            .foregroundStyle(primaryText)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                            .multilineTextAlignment(.center)
                        Text(player.current?.subtitle ?? "")
                            .font(.system(size: subtitleSize))
                            .foregroundStyle(secondaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .padding(.horizontal, 30)

                    likesRow
                        .padding(.top, 14)

                    progressBar
                        .padding(.horizontal, 30)
                        .padding(.top, 20)

                    transport
                        .padding(.top, 22)

                    Spacer(minLength: 14)
                }
            }
            .overlay(alignment: .topTrailing) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(primaryText)
                        .frame(width: 38, height: 38)
                        .background(chipBackground, in: Circle())
                        .overlay(Circle().stroke(chipStroke, lineWidth: 1))
                        // 视觉 38，触控区补到 HIG 下限 44
                        .frame(width: Theme.minTouch, height: Theme.minTouch)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 15)
                .padding(.top, 11)
                .accessibilityLabel("关闭播放页")
            }
        }
        .task(id: player.current?.id) {
            await loadLyrics()
        }
        .task(id: player.current?.artworkURL) {
            guard let url = player.current?.artworkURL else {
                glowColor = nil
                return
            }
            let color = await CoverColor.color(for: url)
            if player.current?.artworkURL == url {
                withAnimation(.easeInOut(duration: 0.7)) { glowColor = color }
            }
        }
    }

    /// 舞台：黑胶唱片 ⇄ 滚动歌词（同高，切换时控件不跳）
    private func stage(disc: CGFloat) -> some View {
        ZStack {
            if showLyrics {
                if lyricLines.isEmpty {
                    LyricsPlaceholder(loading: lyricsLoading, immersive: immersive)
                } else {
                    LyricsView(
                        lines: lyricLines,
                        currentTime: dragging ?? player.currentTime,
                        immersive: immersive
                    ) { time in
                        player.seek(to: time)
                    }
                }
            } else {
                vinylStage(disc: disc)
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.35)) { showLyrics = true }
                    }
            }
        }
        .frame(height: disc * 340 / 300)
        .animation(.easeInOut(duration: 0.35), value: showLyrics)
    }

    @MainActor private func loadLyrics() async {
        guard let track = player.current else {
            lyricLines = []
            return
        }
        lyricsLoading = true
        let lines = await LyricsService.shared.lyrics(for: track)
        // 切歌后旧结果不覆盖新歌
        if player.current?.id == track.id {
            lyricLines = lines
            lyricsLoading = false
        }
    }

    /// 黑胶主视觉：光晕、唱片、唱针同比例缩放（基准直径 300）。
    /// 光晕染封面主色（无封面/黑白封面回退树莓红），沉浸模式下更浓。
    private func vinylStage(disc: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill((glowColor ?? Theme.accent).opacity(immersive ? 0.38 : 0.14))
                .frame(width: disc * 1.1, height: disc * 1.1)
                .blur(radius: disc * 0.153)
            SpinningVinyl(
                artworkURL: player.current?.artworkURL,
                size: disc,
                spinning: player.isPlaying
            )
            tonearm(disc: disc)
        }
        .frame(height: disc * 340 / 300)
        .accessibilityHidden(true)
    }

    private func tonearm(disc: CGFloat) -> some View {
        let k = disc / 300
        return ZStack(alignment: .topTrailing) {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.75), Color(white: 0.45)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 7 * k, height: 128 * k)
                .rotationEffect(.degrees(player.isPlaying ? 24 : 8), anchor: .top)
                .offset(x: -34 * k, y: 6 * k)
            Circle()
                .fill(Theme.panelRaised)
                .frame(width: 34 * k, height: 34 * k)
                .overlay(Circle().stroke(Theme.hairline, lineWidth: 1))
                .overlay(Circle().fill(Theme.accent).frame(width: 10 * k, height: 10 * k))
                .offset(x: -20 * k, y: -8 * k)
        }
        .frame(width: 320 * k, height: 340 * k, alignment: .topTrailing)
        .animation(.spring(response: 0.7, dampingFraction: 0.8), value: player.isPlaying)
        .allowsHitTesting(false)
    }

    /// 点赞微形变：爱心 pop + 光环，收藏数 3D 鼓轮滚动；右侧歌词/唱片切换
    private var likesRow: some View {
        ZStack {
            HStack(spacing: 6) {
                HeartLikeButton(liked: favorites.contains(player.current), immersive: immersive) {
                    guard let cur = player.current else { return false }
                    let on = favorites.toggle(cur)
                    countUp = on
                    return on
                }
                HStack(spacing: 4) {
                    RollingCount(value: favorites.count, up: countUp)
                    Text("首喜欢")
                }
                .font(.system(size: likesSize, weight: .medium))
                .tracking(-0.1)
                .foregroundStyle(primaryText)
                .animation(.spring(response: 0.38, dampingFraction: 0.82), value: favorites.count)
            }
            .opacity(player.current == nil ? 0.35 : 1)
            .disabled(player.current == nil)

            HStack {
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.35)) { showLyrics.toggle() }
                } label: {
                    Image(systemName: showLyrics ? "opticaldisc" : "text.quote")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(showLyrics ? Theme.onAccent : secondaryText)
                        .frame(width: 44, height: 44)
                        .background(showLyrics ? Theme.accent : chipBackground, in: Circle())
                        .overlay(Circle().stroke(chipStroke, lineWidth: showLyrics ? 0 : 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(showLyrics ? "显示唱片" : "显示歌词")
            }
            .padding(.horizontal, 30)
        }
    }

    private var progressBar: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let value = dragging ?? player.currentTime
                let ratio = player.duration > 0 ? min(1, max(0, value / player.duration)) : 0
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(immersive ? Color.white.opacity(0.3) : Theme.hairline)
                        .frame(height: 6)
                    Capsule()
                        .fill(immersive ? Color.white : Theme.accent)
                        .frame(width: geo.size.width * ratio, height: 6)
                    Circle()
                        .fill(immersive ? Color.white : Theme.panelRaised)
                        .frame(width: 18, height: 18)
                        .overlay(Circle().stroke(immersive ? Color.white.opacity(0.4) : Theme.accent,
                                                 lineWidth: 2.5))
                        .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                        .offset(x: geo.size.width * ratio - 9)
                }
                .frame(height: 22)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            guard player.duration > 0 else { return }
                            let r = min(1, max(0, gesture.location.x / geo.size.width))
                            dragging = r * player.duration
                        }
                        .onEnded { _ in
                            if let dragging {
                                player.seek(to: dragging)
                            }
                            dragging = nil
                        }
                )
            }
            .frame(height: 22)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("播放进度")
            .accessibilityValue(
                "\(timeText(dragging ?? player.currentTime))，共 \(timeText(player.duration))"
            )
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment:
                    player.seek(to: min(player.duration, player.currentTime + 10))
                case .decrement:
                    player.seek(to: max(0, player.currentTime - 10))
                @unknown default:
                    break
                }
            }

            HStack {
                Text(timeText(dragging ?? player.currentTime))
                Spacer()
                Text("-" + timeText(max(0, player.duration - (dragging ?? player.currentTime))))
            }
            .font(.system(size: timeSize, weight: .medium, design: .monospaced))
            .foregroundStyle(secondaryText)
            .accessibilityHidden(true)
        }
    }

    private var transport: some View {
        HStack(spacing: 0) {
            transportButton(
                icon: "shuffle",
                label: player.shuffle ? "随机播放，已开启" : "随机播放，已关闭",
                active: player.shuffle
            ) { player.toggleShuffle() }

            Spacer()

            PressDeform(label: "上一首") { player.previous() } content: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 27, weight: .semibold))
                    .foregroundStyle(primaryText)
                    .frame(width: 56, height: 56)
            }

            Spacer()

            MorphPlayButton(
                isPlaying: player.isPlaying,
                isLoading: player.isLoading,
                diameter: 78,
                glyph: 27
            ) { player.toggle() }

            Spacer()

            PressDeform(label: "下一首") { player.next() } content: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 27, weight: .semibold))
                    .foregroundStyle(primaryText)
                    .frame(width: 56, height: 56)
            }

            Spacer()

            transportButton(
                icon: player.repeatMode.symbol,
                label: "循环播放，\(player.repeatMode.title)",
                active: player.repeatMode != .off
            ) { player.cycleRepeat() }
        }
        .padding(.horizontal, 34)
    }

    private func transportButton(icon: String, label: String, active: Bool,
                                 action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(active ? Theme.onAccent : secondaryText)
                .frame(width: 44, height: 44)
                .background(active ? Theme.accent : chipBackground, in: Circle())
                .overlay(Circle().stroke(chipStroke, lineWidth: active ? 0 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func timeText(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
