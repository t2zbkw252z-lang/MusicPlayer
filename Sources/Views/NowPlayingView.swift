import SwiftUI

struct NowPlayingView: View {
    @EnvironmentObject private var player: PlayerEngine
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var favorites = Favorites.shared
    @State private var dragging: Double? = nil
    @State private var countUp = true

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
                CanvasBackground()

                VStack(spacing: 0) {
                    Capsule()
                        .fill(Theme.ink3.opacity(0.5))
                        .frame(width: 40, height: 5)
                        .padding(.top, 10)

                    Spacer(minLength: 8)

                    vinylStage(disc: disc)

                    Spacer(minLength: 8)

                    VStack(spacing: 7) {
                        Text(player.current?.title ?? "未在播放")
                            .font(.system(size: titleSize, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                            .multilineTextAlignment(.center)
                        Text(player.current?.subtitle ?? "")
                            .font(.system(size: subtitleSize))
                            .foregroundStyle(Theme.ink2)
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
                        .foregroundStyle(Theme.ink)
                        .frame(width: 38, height: 38)
                        .background(Theme.panelRaised, in: Circle())
                        .overlay(Circle().stroke(Theme.hairline, lineWidth: 1))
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
    }

    /// 黑胶主视觉：光晕、唱片、唱针同比例缩放（基准直径 300）
    private func vinylStage(disc: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(Theme.accent.opacity(0.14))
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

    /// 点赞微形变：爱心 pop + 光环，收藏数 3D 鼓轮滚动
    private var likesRow: some View {
        HStack(spacing: 6) {
            HeartLikeButton(liked: favorites.contains(player.current)) {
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
            .foregroundStyle(Theme.ink)
            .animation(.spring(response: 0.38, dampingFraction: 0.82), value: favorites.count)
        }
        .opacity(player.current == nil ? 0.35 : 1)
        .disabled(player.current == nil)
    }

    private var progressBar: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let value = dragging ?? player.currentTime
                let ratio = player.duration > 0 ? min(1, max(0, value / player.duration)) : 0
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.hairline)
                        .frame(height: 6)
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: geo.size.width * ratio, height: 6)
                    Circle()
                        .fill(Theme.panelRaised)
                        .frame(width: 18, height: 18)
                        .overlay(Circle().stroke(Theme.accent, lineWidth: 2.5))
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
            .foregroundStyle(Theme.ink2)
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
                    .foregroundStyle(Theme.ink)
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
                    .foregroundStyle(Theme.ink)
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
                .foregroundStyle(active ? Theme.onAccent : Theme.ink2)
                .frame(width: 44, height: 44)
                .background(active ? Theme.accent : Theme.panelRaised, in: Circle())
                .overlay(Circle().stroke(Theme.hairline, lineWidth: active ? 0 : 1))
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
