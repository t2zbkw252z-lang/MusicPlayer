import SwiftUI

struct NowPlayingView: View {
    /// 点队列钮：关播放页并跳队列 tab（RootView 注入）
    var onOpenQueue: () -> Void = {}
    @EnvironmentObject private var player: PlayerEngine
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var favorites = Favorites.shared
    @State private var dragging: Double? = nil
    @State private var countUp = true
    @State private var showLyrics = false
    @State private var lyricLines: [LyricLine] = []
    @State private var lyricsLoading = false
    @State private var glowColor: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    /// 丝绸背景随歌变色、随系统外观变明暗；Silk 色为动态色自动翻转
    private var primaryText: Color { Silk.ink }
    private var secondaryText: Color { Silk.ink2 }
    private var chipBackground: Color { Silk.chip }
    private var chipStroke: Color { Silk.chipStroke }

    private var subtitleText: String {
        guard let current = player.current else { return "" }
        if let notice = player.sourceNotice {
            return "\(current.subtitle) · \(notice)"
        }
        return current.subtitle
    }

    @ScaledMetric(relativeTo: .title) private var titleSize: CGFloat = 30
    @ScaledMetric(relativeTo: .body) private var subtitleSize: CGFloat = 16
    @ScaledMetric(relativeTo: .body) private var lyricLineSize: CGFloat = 16.5
    @ScaledMetric(relativeTo: .caption) private var likesSize: CGFloat = 11.5
    @ScaledMetric(relativeTo: .caption) private var timeSize: CGFloat = 12

    var body: some View {
        GeometryReader { geo in
            // 唱片直径：宽的 78% 与高的 38% 取小（约 300pt 量级），
            // 给下方左对齐信息区留出呼吸感；光晕/唱针/舞台高按直径比例派生。
            let disc = min(geo.size.width * 0.78, geo.size.height * 0.38)

            ZStack {
                SilkBackground(tint: glowColor, seed: player.current?.id)

                VStack(spacing: 0) {
                    Capsule()
                        .fill(Silk.ink3.opacity(0.55))
                        .frame(width: 40, height: 5)
                        .padding(.top, 10)

                    Spacer(minLength: 4)

                    stage(disc: disc)

                    Spacer(minLength: 4)

                    metaBlock
                        .padding(.horizontal, 28)

                    progressBar
                        .padding(.horizontal, 28)
                        .padding(.top, 18)

                    transport
                        .padding(.top, 20)

                    Spacer(minLength: 12)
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
        // 不强制浅色：跟随系统/应用外观，深色模式背景变深色丝绸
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
                    LyricsPlaceholder(loading: lyricsLoading)
                } else {
                    LyricsView(
                        lines: lyricLines,
                        currentTime: dragging ?? player.currentTime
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
    /// 光晕染封面主色（无封面/黑白封面回退树莓红），澄澈背景上保持淡。
    private func vinylStage(disc: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill((glowColor ?? Theme.accent).opacity(0.16))
                .frame(width: disc * 1.1, height: disc * 1.1)
                .blur(radius: disc * 0.153)
            SpinningVinyl(
                artworkURL: player.current?.artworkURL,
                size: disc,
                spinning: player.isPlaying,
                holeColor: colorScheme == .dark
                    ? Silk.hex(0x1C1F26) : Silk.hex(0xEEF5FE)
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
                .fill(Color.white)
                .frame(width: 34 * k, height: 34 * k)
                .overlay(Circle().stroke(Silk.chipStroke, lineWidth: 1))
                .shadow(color: Silk.ink3.opacity(0.35), radius: 6 * k, y: 3 * k)
                .overlay(Circle().fill(Theme.accent).frame(width: 10 * k, height: 10 * k))
                .offset(x: -20 * k, y: -8 * k)
        }
        .frame(width: 320 * k, height: 340 * k, alignment: .topTrailing)
        .animation(.spring(response: 0.7, dampingFraction: 0.8), value: player.isPlaying)
        .allowsHitTesting(false)
    }

    /// 左对齐信息区（A 排版）：标题行（歌名 + 爱心/喜欢数在右）、
    /// 歌手、单行当前歌词、图标行（只放已有动作：歌词/唱片切换）。
    /// 爱心 pop + 喜欢数鼓轮滚动为微形变控件（参数同参考实现）。
    private var metaBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                Text(player.current?.title ?? "未在播放")
                    .font(.system(size: titleSize, weight: .bold, design: .rounded))
                    .foregroundStyle(primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 8)
                VStack(spacing: 2) {
                    HeartLikeButton(liked: favorites.contains(player.current), size: 26) {
                        guard let cur = player.current else { return false }
                        let on = favorites.toggle(cur)
                        countUp = on
                        return on
                    }
                    HStack(spacing: 3) {
                        RollingCount(value: favorites.count, up: countUp)
                        Text("首喜欢")
                    }
                    .font(.system(size: likesSize, weight: .medium))
                    .foregroundStyle(secondaryText)
                    .animation(.spring(response: 0.38, dampingFraction: 0.82),
                               value: favorites.count)
                }
                .opacity(player.current == nil ? 0.35 : 1)
                .disabled(player.current == nil)
            }

            Text(subtitleText)
                .font(.system(size: subtitleSize))
                .foregroundStyle(secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .padding(.top, 6)

            // 单行当前歌词：跟随进度；无歌词时保留高度不跳版，文案克制
            Text(currentLyricText ?? " ")
                .font(.system(size: lyricLineSize, weight: .semibold))
                .foregroundStyle(primaryText.opacity(0.88))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(height: lyricLineSize * 1.35, alignment: .leading)
                .padding(.top, 18)
                .accessibilityHidden(currentLyricText == nil)

            HStack(spacing: 14) {
                Button {
                    withAnimation(.easeInOut(duration: 0.35)) { showLyrics.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: showLyrics ? "opticaldisc" : "text.quote")
                            .font(.system(size: 14, weight: .semibold))
                        Text(showLyrics ? "唱片" : "歌词")
                            .font(.system(size: 13.5, weight: .semibold))
                    }
                    .foregroundStyle(showLyrics ? Theme.onAccent : secondaryText)
                    .padding(.horizontal, 14)
                    .frame(minHeight: Theme.minTouch)
                    .background(showLyrics ? Theme.accent : chipBackground, in: Capsule())
                    .overlay(Capsule().stroke(chipStroke, lineWidth: showLyrics ? 0 : 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(showLyrics ? "显示唱片" : "显示歌词")
                Spacer()
            }
            .padding(.top, 16)
        }
    }

    /// 当前唱到的歌词行（与 LyricsView 同步逻辑一致：time <= now + 0.2）
    private var currentLyricText: String? {
        guard !lyricLines.isEmpty else { return nil }
        let now = dragging ?? player.currentTime
        var text: String? = nil
        for line in lyricLines {
            if line.time <= now + 0.2 { text = line.text } else { break }
        }
        return text
    }

    private var progressBar: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let value = dragging ?? player.currentTime
                let ratio = player.duration > 0 ? min(1, max(0, value / player.duration)) : 0
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Silk.track)
                        .frame(height: 6)
                    Capsule()
                        .fill(Silk.ink)
                        .frame(width: geo.size.width * ratio, height: 6)
                    Circle()
                        .fill(Silk.knob)
                        .frame(width: 18, height: 18)
                        .overlay(Circle().stroke(Silk.ink, lineWidth: 2))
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
            // 播放顺序（排序）：图标 + 小字标注当前模式，点按循环切换
            // 列表循环 → 随机 → 单曲循环 → 顺序播放，与队列页同状态源
            Button {
                player.cyclePlayMode()
            } label: {
                VStack(spacing: 3) {
                    Image(systemName: player.playMode.symbol)
                        .font(.system(size: 17, weight: .semibold))
                    Text(player.playMode.shortTitle)
                        .font(.system(size: 10.5, weight: .semibold))
                }
                .foregroundStyle(player.playMode == .sequential
                                 ? secondaryText : Theme.onAccent)
                .frame(width: 52, height: 52)
                .background(player.playMode == .sequential
                            ? chipBackground : Theme.accent,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(chipStroke,
                                lineWidth: player.playMode == .sequential ? 1 : 0)
                )
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("播放顺序，\(player.playMode.title)，点按切换")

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

            // 队列钮与左侧模式钮同宽，控制区左右对称
            Button {
                onOpenQueue()
            } label: {
                VStack(spacing: 3) {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 17, weight: .semibold))
                    Text("队列")
                        .font(.system(size: 10.5, weight: .semibold))
                }
                .foregroundStyle(secondaryText)
                .frame(width: 52, height: 52)
                .background(chipBackground,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(chipStroke, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("播放队列")
        }
        .padding(.horizontal, 28)
    }

    private func timeText(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
