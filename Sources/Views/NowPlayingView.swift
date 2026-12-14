import SwiftUI

struct NowPlayingView: View {
    @EnvironmentObject private var player: PlayerEngine
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var favorites = Favorites.shared
    @State private var dragging: Double? = nil
    @State private var countUp = true

    var body: some View {
        ZStack {
            CanvasBackground()

            VStack(spacing: 0) {
                Capsule()
                    .fill(Theme.ink3.opacity(0.5))
                    .frame(width: 40, height: 5)
                    .padding(.top, 10)

                Spacer(minLength: 8)

                // 黑胶主视觉
                ZStack {
                    Circle()
                        .fill(Theme.accent.opacity(0.14))
                        .frame(width: 330, height: 330)
                        .blur(radius: 46)
                    SpinningVinyl(
                        artworkURL: player.current?.artworkURL,
                        size: 300,
                        spinning: player.isPlaying
                    )
                    // 唱针
                    tonearm
                }
                .frame(height: 340)

                Spacer(minLength: 8)

                VStack(spacing: 7) {
                    Text(player.current?.title ?? "未在播放")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                    HStack(spacing: 8) {
                        Text(player.current?.subtitle ?? "")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.ink2)
                            .lineLimit(1)
                    }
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
            }
            .buttonStyle(.plain)
            .padding(.trailing, 18)
            .padding(.top, 14)
        }
    }

    private var tonearm: some View {
        ZStack(alignment: .topTrailing) {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.75), Color(white: 0.45)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 7, height: 128)
                .rotationEffect(.degrees(player.isPlaying ? 24 : 8), anchor: .top)
                .offset(x: -34, y: 6)
            Circle()
                .fill(Theme.panelRaised)
                .frame(width: 34, height: 34)
                .overlay(Circle().stroke(Theme.hairline, lineWidth: 1))
                .overlay(Circle().fill(Theme.accent).frame(width: 10, height: 10))
                .offset(x: -20, y: -8)
        }
        .frame(width: 320, height: 340, alignment: .topTrailing)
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
            .font(.system(size: 14.5, weight: .medium))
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

            HStack {
                Text(timeText(dragging ?? player.currentTime))
                Spacer()
                Text("-" + timeText(max(0, player.duration - (dragging ?? player.currentTime))))
            }
            .font(.system(size: 12, weight: .medium, design: .monospaced))
            .foregroundStyle(Theme.ink2)
        }
    }

    private var transport: some View {
        HStack(spacing: 0) {
            transportButton(
                icon: "shuffle",
                active: player.shuffle
            ) { player.toggleShuffle() }

            Spacer()

            PressDeform { player.previous() } content: {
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

            PressDeform { player.next() } content: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 27, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 56, height: 56)
            }

            Spacer()

            transportButton(
                icon: player.repeatMode.symbol,
                active: player.repeatMode != .off
            ) { player.cycleRepeat() }
        }
        .padding(.horizontal, 34)
    }

    private func transportButton(icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(active ? Theme.onAccent : Theme.ink2)
                .frame(width: 44, height: 44)
                .background(active ? Theme.accent : Theme.panelRaised, in: Circle())
                .overlay(Circle().stroke(Theme.hairline, lineWidth: active ? 0 : 1))
        }
        .buttonStyle(.plain)
    }

    private func timeText(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
