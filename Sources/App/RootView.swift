import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case library, search, qq, queue, stats, settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .library: return "本地"
        case .search: return "在线"
        case .qq: return "QQ"
        case .queue: return "队列"
        case .stats: return "统计"
        case .settings: return "设置"
        }
    }

    var icon: String {
        switch self {
        case .library: return "opticaldisc.fill"
        case .search: return "waveform"
        case .qq: return "music.note.list"
        case .queue: return "list.bullet"
        case .stats: return "chart.bar.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var player: PlayerEngine
    @State private var tab: AppTab = .library
    @State private var showNowPlaying = false

    var body: some View {
        ZStack {
            CanvasBackground()

            Group {
                switch tab {
                case .library: LibraryView()
                case .search: SearchView()
                case .qq: QQView()
                case .queue: QueueView()
                case .stats: StatsView()
                case .settings: SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 10) {
                if player.current != nil {
                    MiniPlayer { showNowPlaying = true }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                tabBar
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .animation(.spring(response: 0.45, dampingFraction: 0.85), value: player.current?.id)
        }
        .sheet(isPresented: $showNowPlaying) {
            NowPlayingView()
                .environmentObject(player)
                .presentationDragIndicator(.hidden)
        }
        .alert(
            "出错了",
            isPresented: Binding(
                get: { player.errorMessage != nil },
                set: { if !$0 { player.errorMessage = nil } }
            )
        ) {
            Button("好") { player.errorMessage = nil }
        } message: {
            Text(player.errorMessage ?? "")
        }
        .tint(Theme.accent)
    }

    private var tabBar: some View {
        HStack(spacing: 2) {
            ForEach(AppTab.allCases) { item in
                Button {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        tab = item
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon)
                            .font(.system(size: 18, weight: .semibold))
                        Text(item.title)
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(tab == item ? Theme.onAccent : Theme.ink2)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        tab == item ? Theme.accent : Color.clear,
                        in: Capsule()
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(5)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(0.12), radius: 18, y: 8)
    }
}

struct MiniPlayer: View {
    @EnvironmentObject private var player: PlayerEngine
    var onTap: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            SpinningVinyl(
                artworkURL: player.current?.artworkURL,
                size: 44,
                spinning: player.isPlaying
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(player.current?.title ?? "")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(player.current?.subtitle ?? "")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if player.isLoading {
                ProgressView()
                    .tint(Theme.accent)
                    .scaleEffect(0.85)
            }

            Button {
                player.toggle()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 42, height: 42)
                    .background(Theme.accent, in: Circle())
            }
            .buttonStyle(.plain)

            Button {
                player.next()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 34, height: 42)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.12), radius: 18, y: 8)
        .overlay(alignment: .bottom) {
            // 底部细进度线
            GeometryReader { geo in
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: geo.size.width * progress, height: 2.5)
            }
            .frame(height: 2.5)
            .padding(.horizontal, 22)
            .offset(y: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onTapGesture { onTap() }
    }

    private var progress: CGFloat {
        guard player.duration > 0 else { return 0 }
        return min(1, max(0, player.currentTime / player.duration))
    }
}
