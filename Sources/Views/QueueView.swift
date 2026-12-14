import SwiftUI

struct QueueView: View {
    @EnvironmentObject private var player: PlayerEngine

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(
                title: "队列",
                subtitle: player.queue.isEmpty ? "接下来放什么" : headerText,
                trailing: AnyView(
                    HStack(spacing: 10) {
                        modeButton(icon: "shuffle", active: player.shuffle) {
                            player.toggleShuffle()
                        }
                        modeButton(icon: player.repeatMode.symbol, active: player.repeatMode != .off) {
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
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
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

    private func modeButton(icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(active ? Theme.onAccent : Theme.ink)
                .frame(width: 40, height: 40)
                .background(active ? Theme.accent : Theme.panelRaised, in: Circle())
                .overlay(Circle().stroke(Theme.hairline, lineWidth: active ? 0 : 1))
                .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
    }
}
