import SwiftUI

struct QueueView: View {
    @EnvironmentObject private var player: PlayerEngine

    var body: some View {
        NavigationStack {
            List {
                if player.queue.isEmpty {
                    emptyState
                } else {
                    queueSection
                }
            }
            .listStyle(.plain)
            .navigationTitle("播放队列")
            .toolbar { toolbarItems }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "list.bullet")
                .font(.system(size: 26))
                .foregroundStyle(.secondary)
            Text("队列是空的")
                .font(.headline)
            Text("去「本地」「在线」或「QQ 音乐」点一首歌")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
        .listRowSeparator(.hidden)
    }

    private var queueSection: some View {
        Section {
            ForEach(player.queue.indices, id: \.self) { idx in
                row(at: idx)
            }
            .onDelete(perform: deleteRows)
        } header: {
            Text(headerText)
        }
    }

    private func row(at idx: Int) -> some View {
        let track = player.queue[idx]
        let isCurrent = (player.current?.id == track.id)
        return Button {
            player.playQueue(at: idx)
        } label: {
            HStack(spacing: 6) {
                if isCurrent {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.green)
                }
                TrackRow(track: track)
            }
        }
        .buttonStyle(.plain)
    }

    private var headerText: String {
        var text = "\(player.queue.count) 首"
        text += " · \(player.repeatMode.title)"
        if player.shuffle { text += " · 随机" }
        return text
    }

    private var toolbarItems: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            HStack(spacing: 14) {
                Button(action: { player.toggleShuffle() }) {
                    Image(systemName: "shuffle")
                        .foregroundStyle(player.shuffle ? Color.green : Color.primary)
                }
                Button(action: { player.cycleRepeat() }) {
                    Image(systemName: player.repeatMode.symbol)
                        .foregroundStyle(player.repeatMode == .off ? Color.primary : Color.green)
                }
            }
        }
    }

    private func deleteRows(_ offsets: IndexSet) {
        player.removeFromQueue(at: offsets)
    }
}
