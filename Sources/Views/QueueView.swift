import SwiftUI

struct QueueView: View {
    @EnvironmentObject private var player: PlayerEngine

    @ScaledMetric(relativeTo: .footnote) private var indexFontSize: CGFloat = 13

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(
                title: "队列",
                subtitle: player.queue.isEmpty ? "接下来放什么" : headerText,
                trailing: AnyView(
                    HStack(spacing: 10) {
                        modeButton(
                            icon: "shuffle",
                            label: player.shuffle ? "随机播放，已开启" : "随机播放，已关闭",
                            active: player.shuffle
                        ) {
                            player.toggleShuffle()
                        }
                        modeButton(
                            icon: player.repeatMode.symbol,
                            label: "循环播放，\(player.repeatMode.title)",
                            active: player.repeatMode != .off
                        ) {
                            player.cycleRepeat()
                        }
                    }
                )
            )

            if player.queue.isEmpty {
                ScrollView {
                    EmptyStateView(
                        title: "队列是空的",
                        message: "去「本地」「在线」或「QQ」\n点一首歌，唱片就转起来了"
                    )
                    .padding(.top, 30)
                }
            } else {
                List {
                    ForEach(player.queue.indices, id: \.self) { idx in
                        row(at: idx)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                    }
                    .onDelete { offsets in
                        player.removeFromQueue(at: offsets)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
    }

    private func row(at idx: Int) -> some View {
        let track = player.queue[idx]
        let isCurrent = player.current?.id == track.id
        return Button {
            player.playQueue(at: idx)
        } label: {
            HStack(spacing: 10) {
                Text("\(idx + 1)")
                    .font(.system(size: indexFontSize, weight: .bold, design: .monospaced))
                    .foregroundStyle(isCurrent ? Theme.accent : Theme.ink3)
                    .frame(width: 26)
                TrackRow(track: track, isCurrent: isCurrent, isPlaying: player.isPlaying)
            }
        }
        .buttonStyle(.plain)
    }

    private var headerText: String {
        var text = "\(player.queue.count) 首 · \(player.repeatMode.title)"
        if player.shuffle { text += " · 随机" }
        return text
    }

    private func modeButton(icon: String, label: String, active: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(active ? Theme.onAccent : Theme.ink)
                .frame(width: 40, height: 40)
                .background(active ? Theme.accent : Theme.panelRaised, in: Circle())
                .overlay(Circle().stroke(Theme.hairline, lineWidth: active ? 0 : 1))
                .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
                // 视觉 40，触控区补到 HIG 下限 44
                .frame(width: Theme.minTouch, height: Theme.minTouch)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
