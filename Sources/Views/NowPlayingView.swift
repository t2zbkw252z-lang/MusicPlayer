import SwiftUI

struct NowPlayingView: View {
    @EnvironmentObject private var player: PlayerEngine
    @Environment(\.dismiss) private var dismiss
    @State private var dragging: Double?

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(white: 0.16), Color(white: 0.05)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {
                Capsule()
                    .fill(Color.white.opacity(0.25))
                    .frame(width: 38, height: 5)
                    .padding(.top, 8)

                Spacer(minLength: 0)

                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white.opacity(0.07))
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        AsyncImage(url: player.current?.artworkURL) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Image(systemName: "music.note")
                                .font(.system(size: 62, weight: .thin))
                                .foregroundStyle(.white.opacity(0.35))
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .padding(.horizontal, 34)

                VStack(spacing: 6) {
                    Text(player.current?.title ?? "未在播放")
                        .font(.system(size: 19, weight: .semibold))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                    Text(player.current?.subtitle ?? "")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 24)

                VStack(spacing: 4) {
                    Slider(
                        value: Binding(
                            get: { dragging ?? player.currentTime },
                            set: { dragging = $0 }
                        ),
                        in: 0...max(player.duration, 1)
                    ) { editing in
                        if !editing, let d = dragging {
                            player.seek(to: d)
                            dragging = nil
                        }
                    }
                    .tint(.white)

                    HStack {
                        Text(timeText(dragging ?? player.currentTime))
                        Spacer()
                        Text("-" + timeText(max(0, player.duration - (dragging ?? player.currentTime))))
                    }
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 28)

                HStack(spacing: 30) {
                    Button { player.toggleShuffle() } label: {
                        Image(systemName: "shuffle")
                            .foregroundStyle(player.shuffle ? Color.green : Color.white.opacity(0.6))
                    }
                    Button { player.previous() } label: {
                        Image(systemName: "backward.fill")
                    }
                    Button {
                        player.toggle()
                    } label: {
                        ZStack {
                            Circle().fill(Color.white).frame(width: 70, height: 70)
                            if player.isLoading {
                                ProgressView().tint(.black)
                            } else {
                                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                    .font(.system(size: 26))
                                    .foregroundStyle(.black)
                            }
                        }
                    }
                    Button { player.next() } label: {
                        Image(systemName: "forward.fill")
                    }
                    Button { player.cycleRepeat() } label: {
                        Image(systemName: player.repeatMode.symbol)
                            .foregroundStyle(player.repeatMode == .off ? Color.white.opacity(0.6) : Color.green)
                    }
                }
                .font(.system(size: 21))
                .foregroundStyle(.white)
                .padding(.top, 4)

                Spacer(minLength: 0)

                if let q = player.current?.sourceLabel {
                    Text("来源 · \(q)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 18)
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 15, weight: .semibold))
                    .padding(10)
                    .background(Color.white.opacity(0.1), in: Circle())
            }
            .padding(.trailing, 16)
            .padding(.top, 12)
            .foregroundStyle(.white)
        }
    }

    private func timeText(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
