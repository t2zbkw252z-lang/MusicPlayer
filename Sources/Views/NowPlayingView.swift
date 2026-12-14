import SwiftUI

/// 播放页（Fathom Veil 圆角卡片 sheet，顶角 r28）。
/// 双样式可切换并记住选择：
/// - 胶片：黑胶唱片 + 唱针舞台，封面氛围透进深海蓝地面
/// - 海报：封面全屏动态海报（慢速 Ken Burns），控件压在面纱/暗罩上
/// 歌词切换在两种样式下都可用，控件位置不跳。
struct NowPlayingView: View {
    @EnvironmentObject private var player: PlayerEngine
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var favorites = Favorites.shared

    /// 播放样式：vinyl 胶片 / poster 全屏动态海报（持久化）
    @AppStorage("nowPlaying.style") private var styleRaw = "vinyl"
    private var isPoster: Bool { styleRaw == "poster" }

    @State private var dragging: Double? = nil
    @State private var countUp = true
    @State private var showLyrics = false
    @State private var lyricLines: [LyricLine] = []
    @State private var lyricsLoading = false
    @State private var glowColor: Color? = nil
    @State private var posterZoom = false

    @ScaledMetric(relativeTo: .title) private var titleSize: CGFloat = FV.TypeSize.heroTitle
    @ScaledMetric(relativeTo: .body) private var subtitleSize: CGFloat = 16
    @ScaledMetric(relativeTo: .subheadline) private var likesSize: CGFloat = FV.TypeSize.body
    @ScaledMetric(relativeTo: .caption) private var timeSize: CGFloat = 13

    var body: some View {
        GeometryReader { geo in
            // 唱片直径：宽的 82% 与高的 42% 取小，SE 到 Pro Max 都严丝合缝
            let disc = min(geo.size.width * 0.82, geo.size.height * 0.42)

            ZStack {
                background

                VStack(spacing: 0) {
                    Capsule()
                        .fill(Color.white.opacity(0.35))
                        .frame(width: 40, height: 5)
                        .padding(.top, 10)

                    Spacer(minLength: 8)

                    stage(disc: disc)

                    Spacer(minLength: 8)

                    titleBlock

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
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(FV.text)
                        .frame(width: FV.glassButtonSize, height: FV.glassButtonSize)
                        .background(FV.glassButton, in: Circle())
                        .overlay(Circle().strokeBorder(FV.buttonOutline, lineWidth: 1))
                        .frame(width: FV.minTouch, height: FV.minTouch)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 15)
                .padding(.top, 11)
                .accessibilityLabel("关闭播放页")
            }
            .animation(FV.Motion.crossfade, value: styleRaw)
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
                withAnimation(FV.Motion.crossfade) { glowColor = color }
            }
        }
    }

    // MARK: - 背景（胶片：氛围面纱 / 海报：封面全屏）

    @ViewBuilder
    private var background: some View {
        if isPoster, let url = player.current?.artworkURL {
            posterBackground(url: url)
        } else {
            AmbientBackground(
                artworkURL: player.current?.artworkURL,
                trackID: player.current?.id
            )
        }
    }

    /// 全屏动态海报：封面填满播放器，慢速推近 + 漂移（Ken Burns），
    /// 下半压图片暗罩保证白字可读；降低动态效果时静止。
    private func posterBackground(url: URL) -> some View {
        GeometryReader { geo in
            ArtworkImage(url: url, targetSize: max(geo.size.width, geo.size.height))
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
                .scaleEffect(posterZoom ? 1.16 : 1.06)
                .offset(x: posterZoom ? -14 : 10, y: posterZoom ? -18 : 8)
        }
        .overlay(
            LinearGradient(
                colors: [FV.pictureScrim.opacity(0.35), .clear,
                         FV.pictureScrim.opacity(0.72)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .ignoresSafeArea()
        .id(player.current?.id ?? url.absoluteString)
        .transition(.opacity)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 18).repeatForever(autoreverses: true)) {
                posterZoom = true
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: - 舞台（唱片 ⇄ 歌词 ⇄ 海报留白，同高不跳）

    private func stage(disc: CGFloat) -> some View {
        ZStack {
            if showLyrics {
                if lyricLines.isEmpty {
                    LyricsPlaceholder(loading: lyricsLoading, immersive: true)
                } else {
                    LyricsView(
                        lines: lyricLines,
                        currentTime: dragging ?? player.currentTime,
                        immersive: true
                    ) { time in
                        player.seek(to: time)
                    }
                }
            } else if isPoster {
                if player.current?.artworkURL == nil {
                    posterFallback(disc: disc)
                } else {
                    // 海报本身就是画面，舞台留白让封面透出来
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture {
                            withAnimation(FV.Motion.quick) { showLyrics = true }
                        }
                        .accessibilityHidden(true)
                }
            } else {
                vinylStage(disc: disc)
                    .onTapGesture {
                        withAnimation(FV.Motion.quick) { showLyrics = true }
                    }
            }
        }
        .frame(height: disc * 340 / 300)
        .animation(FV.Motion.quick, value: showLyrics)
    }

    /// 海报模式无封面：深海蓝地面 + 大面纱图框 + 唱片
    private func posterFallback(disc: CGFloat) -> some View {
        VStack(spacing: 14) {
            VinylDisc(artworkURL: nil, size: disc * 0.62)
            FVKicker(text: "暂无封面")
        }
        .frame(width: disc, height: disc * 340 / 300)
        .veil(radius: FV.Radius.picture)
        .accessibilityHidden(true)
    }

    @MainActor private func loadLyrics() async {
        guard let track = player.current else {
            lyricLines = []
            return
        }
        lyricsLoading = true
        let lines = await LyricsService.shared.lyrics(for: track)
        if player.current?.id == track.id {
            lyricLines = lines
            lyricsLoading = false
        }
    }

    /// 黑胶舞台：光晕染封面主色（无封面/黑白封面回退冰色），唱针同比例
    private func vinylStage(disc: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill((glowColor ?? FV.ice).opacity(0.30))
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
                        colors: [Color(white: 0.85), Color(white: 0.55)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 7 * k, height: 128 * k)
                .rotationEffect(.degrees(player.isPlaying ? 24 : 8), anchor: .top)
                .offset(x: -34 * k, y: 6 * k)
            Circle()
                .fill(FV.capsule)
                .frame(width: 34 * k, height: 34 * k)
                .overlay(Circle().fill(FV.onCapsule).frame(width: 10 * k, height: 10 * k))
                .offset(x: -20 * k, y: -8 * k)
        }
        .frame(width: 320 * k, height: 340 * k, alignment: .topTrailing)
        .animation(FV.Motion.enter, value: player.isPlaying)
        .allowsHitTesting(false)
    }

    // MARK: - 标题（kicker 来源 → 歌名 → 歌手）

    private var titleBlock: some View {
        VStack(spacing: 5) {
            if let track = player.current {
                FVKicker(text: track.sourceLabel)
            }
            Text(player.current?.title ?? "未在播放")
                .font(FV.font(titleSize, .medium))
                .foregroundStyle(FV.text)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .multilineTextAlignment(.center)
            Text(player.current?.subtitle ?? "")
                .font(FV.font(subtitleSize))
                .foregroundStyle(FV.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .padding(.horizontal, 30)
    }

    // MARK: - 样式切换 / 喜欢 / 歌词切换

    private var likesRow: some View {
        ZStack {
            HStack(spacing: 6) {
                HeartLikeButton(liked: favorites.contains(player.current), immersive: true) {
                    guard let cur = player.current else { return false }
                    let on = favorites.toggle(cur)
                    countUp = on
                    Haptics.soft()
                    return on
                }
                HStack(spacing: 4) {
                    RollingCount(value: favorites.count, up: countUp)
                    Text("首喜欢")
                }
                .font(FV.font(likesSize, .medium))
                .foregroundStyle(FV.text)
                .animation(FV.Motion.quick, value: favorites.count)
            }
            .opacity(player.current == nil ? 0.35 : 1)
            .disabled(player.current == nil)

            HStack {
                // 左：胶片 ⇄ 海报样式切换
                glassToggle(
                    icon: isPoster ? "opticaldisc" : "photo",
                    active: isPoster,
                    label: isPoster ? "切换到胶片样式" : "切换到全屏海报样式"
                ) {
                    Haptics.soft()
                    withAnimation(FV.Motion.crossfade) {
                        styleRaw = isPoster ? "vinyl" : "poster"
                    }
                }
                Spacer()
                // 右：歌词 ⇄ 舞台
                glassToggle(
                    icon: showLyrics ? "opticaldisc" : "text.quote",
                    active: showLyrics,
                    label: showLyrics ? "显示唱片" : "显示歌词"
                ) {
                    withAnimation(FV.Motion.quick) { showLyrics.toggle() }
                }
            }
            .padding(.horizontal, 30)
        }
    }

    private func glassToggle(icon: String, active: Bool, label: String,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(FV.text)
                .frame(width: FV.glassButtonSize, height: FV.glassButtonSize)
                .background(active ? FV.veilChosen : FV.glassButton, in: Circle())
                .overlay(Circle().strokeBorder(active ? Color.white : FV.buttonOutline,
                                               lineWidth: 1))
                .frame(width: FV.minTouch, height: FV.minTouch)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(active ? "已开启" : "")
    }

    // MARK: - 进度（白填充 + 白轨，圆头）

    private var progressBar: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let value = dragging ?? player.currentTime
                let ratio = player.duration > 0 ? min(1, max(0, value / player.duration)) : 0
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(FV.progressTrack)
                        .frame(height: 6)
                    Capsule()
                        .fill(FV.capsule)
                        .frame(width: geo.size.width * ratio, height: 6)
                    Circle()
                        .fill(FV.capsule)
                        .frame(width: 18, height: 18)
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
            .font(FV.font(timeSize, .medium))
            .monospacedDigit()
            .foregroundStyle(FV.textSecondary)
            .accessibilityHidden(true)
        }
    }

    // MARK: - 传输控制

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
                    .font(.system(size: 27, weight: .medium))
                    .foregroundStyle(FV.text)
                    .frame(width: 56, height: 56)
            }

            Spacer()

            MorphPlayButton(
                isPlaying: player.isPlaying,
                isLoading: player.isLoading,
                diameter: 78,
                glyph: 27
            ) {
                Haptics.soft()
                player.toggle()
            }

            Spacer()

            PressDeform(label: "下一首") { player.next() } content: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 27, weight: .medium))
                    .foregroundStyle(FV.text)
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
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(FV.text)
                .frame(width: FV.glassButtonSize, height: FV.glassButtonSize)
                .background(active ? FV.veilChosen : FV.glassButton, in: Circle())
                .overlay(Circle().strokeBorder(active ? Color.white : FV.buttonOutline,
                                               lineWidth: 1))
                .frame(width: FV.minTouch, height: FV.minTouch)
                .contentShape(Circle())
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
