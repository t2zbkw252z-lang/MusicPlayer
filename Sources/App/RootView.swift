import SwiftUI

struct RootView: View {
    @EnvironmentObject private var player: PlayerEngine
    @State private var showNowPlaying = false

    var body: some View {
        TabView {
            LibraryView()
                .tabItem { Label("本地", systemImage: "folder.fill") }

            SearchView()
                .tabItem { Label("在线", systemImage: "magnifyingglass") }

            QQView()
                .tabItem { Label("QQ 音乐", systemImage: "music.note.list") }

            QueueView()
                .tabItem { Label("队列", systemImage: "text.line.first.and.arrowtriangle.forward") }

            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape.fill") }
        }
        .overlay(alignment: .bottom) {
            if player.current != nil {
                MiniPlayer { showNowPlaying = true }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 58)
            }
        }
        .sheet(isPresented: $showNowPlaying) {
            NowPlayingView()
                .environmentObject(player)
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
    }
}

struct MiniPlayer: View {
    @EnvironmentObject private var player: PlayerEngine
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 34, height: 34)
                    .overlay(
                        Image(systemName: "music.note")
                            .font(.system(size: 14))
                            .foregroundStyle(.white.opacity(0.8))
                    )

                VStack(alignment: .leading, spacing: 1) {
                    Text(player.current?.title ?? "")
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                    Text(player.current?.subtitle ?? "")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if player.isLoading {
                    ProgressView().scaleEffect(0.7)
                }

                Button {
                    player.toggle()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 17))
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)

                Button {
                    player.next()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 15))
                        .frame(width: 30, height: 34)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
