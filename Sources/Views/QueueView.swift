import SwiftUI

struct QueueView: View {
    @EnvironmentObject private var player: PlayerEngine

    var body: some View {
        NavigationStack {
            List {
                if player.queue.isEmpty {
                    ContentUnavailableView(
                        "队列是空的",
                        systemImage: "list.bullet",
                        description: Text("去「本地」「在线」或「QQ 音乐」点一首歌")
                    )
                } else {
                    Section {
                        ForEach(Array(player.queue.enumerated()), id: \.offset) { idx, track in
                            Button {
                                player.playQueue(at: idx)
                            } label: {
                                HStack {
                                    if player.current == track {
                                        Image(systemName: "speaker.wave.2.fill")
                                            .font(.system(size: 11))
                                            .foregroundStyle(.green)
                                    }
                                    TrackRow(track: track)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        .onDelete { player.removeFromQueue(at: $0) }
                    } header: {
                        Text("\(player.queue.count) 首 · 顺序 \(player.repeatMode.title)\(player.shuffle ? " · 随机" : "")")
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("播放队列")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 14) {
                        Button {
                            player.toggleShuffle()
                        } label: {
                            Image(systemName: "shuffle")
                                .foregroundStyle(player.shuffle ? .green : .primary)
                        }
                        Button {
                            player.cycleRepeat()
                        } label: {
                            Image(systemName: player.repeatMode.symbol)
                                .foregroundStyle(player.repeatMode == .off ? .primary : .green)
                        }
                    }
                }
            }
        }
    }
}
