import SwiftUI

// MARK: - 音乐卡片播放与点赞微形变
// 动效参数与参考实现（music-player-micro-controls）逐项一致，只换黑胶配色：
// crisp spring 0.36/0.84 · open 0.42/0.86 · 按压 easeOut 0.09 缩到 0.91 ·
// 爱心 pop spring 0.34/0.5 · 光环 easeOut 0.5 · 鼓轮计数 -78°/透视 0.55

extension Animation {
    static let crisp = Animation.spring(response: 0.36, dampingFraction: 0.84)
    static let open = Animation.spring(response: 0.42, dampingFraction: 0.86)
}

// MARK: - Play / Pause 形变（参考 PlayPauseShape 原样）

struct PlayPauseShape: Shape {
    var t: CGFloat
    var animatableData: CGFloat {
        get { t }
        set { t = newValue }
    }

    func path(in r: CGRect) -> Path {
        let playL: [(CGFloat, CGFloat)] = [(0.04, 0.0), (0.52, 0.25), (0.52, 0.75), (0.04, 1.0)]
        let playR: [(CGFloat, CGFloat)] = [(0.52, 0.25), (1.0, 0.5), (1.0, 0.5), (0.52, 0.75)]
        let pauseL: [(CGFloat, CGFloat)] = [(0.08, 0.03), (0.34, 0.03), (0.34, 0.97), (0.08, 0.97)]
        let pauseR: [(CGFloat, CGFloat)] = [(0.66, 0.03), (0.92, 0.03), (0.92, 0.97), (0.66, 0.97)]
        var p = Path()
        for (a, b) in [(playL, pauseL), (playR, pauseR)] {
            for i in 0..<4 {
                let x = a[i].0 + (b[i].0 - a[i].0) * t
                let y = a[i].1 + (b[i].1 - a[i].1) * t
                let pt = CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
        }
        return p
    }
}

/// 形变播放/暂停按钮：按下 easeOut 0.09 缩到 0.91，松开 crisp 弹回并形变图标。
struct MorphPlayButton: View {
    let isPlaying: Bool
    let isLoading: Bool
    var diameter: CGFloat = 78
    var glyph: CGFloat = 26
    /// true = 树莓红圆底白图标（播放页）；false = 无底色深色图标（MiniPlayer 胶囊内）
    var filled: Bool = true
    let action: () -> Void

    @State private var pressed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if filled {
                Circle()
                    .fill(Theme.accent)
                    .overlay(
                        Circle().fill(
                            LinearGradient(colors: [.white.opacity(0.14), .clear],
                                           startPoint: .top, endPoint: .center)
                        )
                    )
                    .shadow(color: Theme.accent.opacity(0.45), radius: diameter * 0.23, y: diameter * 0.1)
                    .frame(width: diameter, height: diameter)
            }
            if isLoading {
                ProgressView().tint(filled ? .white : Theme.accent)
            } else {
                PlayPauseShape(t: isPlaying ? 1 : 0)
                    .fill(filled ? Color.white : Theme.ink)
                    .overlay(
                        PlayPauseShape(t: isPlaying ? 1 : 0)
                            .stroke(filled ? Color.white : Theme.ink,
                                    style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                    )
                    .frame(width: glyph * 0.94, height: glyph)
                    .offset(x: isPlaying ? 0 : glyph * 0.094)
            }
        }
        // 视觉直径不变，触控区不小于 HIG 下限 44
        .frame(width: max(diameter, Theme.minTouch),
               height: max(diameter, Theme.minTouch))
        .scaleEffect(pressed && !reduceMotion ? 0.91 : 1)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !pressed {
                        withAnimation(.easeOut(duration: 0.09)) { pressed = true }
                    }
                }
                .onEnded { _ in
                    withAnimation(.crisp) { pressed = false }
                    action()
                }
        )
        // Reduce Motion：图标直接切换，不形变
        .animation(reduceMotion ? nil : .crisp, value: isPlaying)
        .accessibilityLabel(isPlaying ? "暂停" : "播放")
        .accessibilityAddTraits(.isButton)
    }
}

/// 普通图标按钮的按压微形变（上一首/下一首等）：同 0.09 / 0.91 / crisp。
struct PressDeform<Content: View>: View {
    let label: String
    let action: () -> Void
    @ViewBuilder let content: () -> Content
    @State private var pressed = false

    var body: some View {
        content()
            .scaleEffect(pressed ? 0.91 : 1)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !pressed {
                            withAnimation(.easeOut(duration: 0.09)) { pressed = true }
                        }
                    }
                    .onEnded { _ in
                        withAnimation(.crisp) { pressed = false }
                        action()
                    }
            )
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
    }
}

// MARK: - 爱心点赞 pop + 光环

struct HeartLikeButton: View {
    let liked: Bool
    var size: CGFloat = 22
    /// 返回切换后的 liked 状态
    let toggle: () -> Bool

    @State private var heartScale: CGFloat = 1
    @State private var ring: CGFloat = 0
    @State private var shownLiked: Bool? = nil
    /// 红心粒子喷射触发计数（点喜欢时递增，取消不喷）
    @State private var burstTrigger = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isLiked: Bool { shownLiked ?? liked }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.accent.opacity(0.55 * Double(1 - ring)), lineWidth: 1.2)
                .frame(width: size + 2, height: size + 2)
                .scaleEffect(0.6 + ring * 1.25)
                .opacity(ring > 0 ? 1 : 0)
            Image(systemName: "heart")
                .font(.system(size: size, weight: .medium))
                .foregroundStyle(Silk.ink2)
                .opacity(isLiked ? 0 : 1)
            Image(systemName: "heart.fill")
                .font(.system(size: size, weight: .medium))
                .foregroundStyle(Theme.accent)
                .opacity(isLiked ? 1 : 0)
                .scaleEffect(isLiked ? 1 : 0.5)
        }
        .scaleEffect(heartScale)
        // 红心粒子喷射层：画布比按钮大，居中溢出不占布局，
        // 在爱心之下喷射（参考粒子在图标下层），不拦截触摸
        .background {
            HeartParticleBurst(trigger: burstTrigger)
                .frame(width: 220, height: 220)
        }
        // 视觉不变，触控区不小于 HIG 下限 44
        .frame(width: max(size + 16, Theme.minTouch),
               height: max(size + 16, Theme.minTouch))
        .contentShape(Rectangle())
        .onTapGesture { runToggle() }
        .onChange(of: liked) { _, new in shownLiked = new }
        .accessibilityLabel(isLiked ? "取消喜欢" : "喜欢")
        .accessibilityAddTraits(.isButton)
    }

    private func runToggle() {
        // Reduce Motion：直接切换，不 pop 不扩散光环
        if reduceMotion {
            shownLiked = toggle()
            return
        }
        Task { @MainActor in
            withAnimation(.easeOut(duration: 0.08)) { heartScale = 0.72 }
            try? await Task.sleep(nanoseconds: 80_000_000)
            let on = toggle()
            withAnimation(.spring(response: 0.34, dampingFraction: 0.5)) {
                heartScale = 1
                shownLiked = on
            }
            if on {
                // 点喜欢才喷粒子，与 pop/光环同一时刻起喷
                burstTrigger += 1
                ring = 0.001
                withAnimation(.easeOut(duration: 0.5)) { ring = 1 }
                try? await Task.sleep(nanoseconds: 550_000_000)
                ring = 0
            }
        }
    }
}

// MARK: - 3D 鼓轮计数（参考 DrumEffect / RollingCount 原样）

struct DrumEffect: ViewModifier {
    let p: Double // -1 above · 0 rest · 1 below
    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(-p * 78), axis: (x: 1, y: 0, z: 0), perspective: 0.55)
            .offset(y: p * 11)
            .opacity(1 - abs(p))
            .blur(radius: abs(p) * 2)
    }
}

struct RollingCount: View {
    let value: Int
    let up: Bool

    var body: some View {
        let digits = Array(String(value))
        HStack(spacing: 0) {
            ForEach(Array(digits.enumerated()), id: \.offset) { _, ch in
                ZStack {
                    Text(String(ch))
                        .monospacedDigit()
                        .id(ch)
                        .transition(.asymmetric(
                            insertion: .modifier(active: DrumEffect(p: up ? 1 : -1),
                                                 identity: DrumEffect(p: 0)),
                            removal: .modifier(active: DrumEffect(p: up ? -1 : 1),
                                               identity: DrumEffect(p: 0))
                        ))
                }
            }
        }
    }
}
