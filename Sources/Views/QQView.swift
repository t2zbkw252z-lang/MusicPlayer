import SwiftUI

struct QQView: View {
    @EnvironmentObject private var player: PlayerEngine
    @State private var input = ""
    @State private var keyword = ""
    @State private var mode: Mode = .playlist
    @State private var results: [Track] = []
    @State private var loading = false
    @State private var message: String?
    @State private var myLists: [QQMusicAPI.PlaylistRef] = []

    enum Mode: String, CaseIterable, Identifiable {
        case playlist, search
        var id: String { rawValue }
        var title: String { self == .playlist ? "取歌单" : "搜歌曲" }
    }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(
                title: "QQ 音乐",
                subtitle: AppConfig.qqLoggedIn ? "会员已登录 · \(AppConfig.qqQuality.title)" : "未填 Cookie，只能搜歌",
                trailing: AnyView(
                    HeaderIconButton(systemImage: "person.crop.circle") {
                        loadMyLists()
                    }
                )
            )

            ScrollView {
                VStack(spacing: 14) {
                    statusCard
                    actionCard

                    if loading {
                        HStack(spacing: 10) {
                            ProgressView().tint(Theme.accent)
                            Text("处理中…")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Theme.ink2)
                        }
                        .padding(.vertical, 4)
                    }

                    if let message {
                        Text(message)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.accent)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                    }

                    if !myLists.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(text: "我的歌单")
                            ForEach(myLists) { item in
                                Button {
                                    input = item.id
                                    loadPlaylist()
                                } label: {
                                    HStack(spacing: 12) {
                                        VinylDisc(artworkURL: nil, size: 40)
                                        Text(item.name)
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(Theme.ink)
                                            .lineLimit(1)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(Theme.ink3)
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                            .stroke(Theme.hairline, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if !results.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(text: "\(results.count) 首")
                            ForEach(results) { track in
                                Button {
                                    player.play(track, in: results)
                                } label: {
                                    TrackRow(
                                        track: track,
                                        isCurrent: player.current?.id == track.id,
                                        isPlaying: player.isPlaying
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .refreshable { loadMyLists() }
        }
    }

    private var statusCard: some View {
        GlassCard(padding: 14) {
            HStack(spacing: 10) {
                Image(systemName: AppConfig.qqLoggedIn ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(AppConfig.qqLoggedIn ? Theme.accent : Color.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text(AppConfig.qqLoggedIn ? "已登录 uin \(AppConfig.qqUIN)" : "还没有会员身份")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text(AppConfig.qqLoggedIn ? "当前音质 \(AppConfig.qqQuality.title)，FLAC 自动本地解密" : "去「设置」粘贴会员 Cookie 后可取会员音质")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.ink2)
                }
                Spacer()
            }
        }
    }

    private var actionCard: some View {
        GlassCard {
            VStack(spacing: 14) {
                HStack(spacing: 4) {
                    ForEach(Mode.allCases) { item in
                        Button {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                                mode = item
                            }
                        } label: {
                            Text(item.title)
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundStyle(mode == item ? Theme.onAccent : Theme.ink2)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(mode == item ? Theme.accent : Color.clear, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .background(Theme.canvas, in: Capsule())

                if mode == .playlist {
                    TextField("粘贴歌单链接或 disstid", text: $input)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.ink)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(Theme.panelRaised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Theme.hairline, lineWidth: 1)
                        )
                    primaryButton(title: "载入歌单", icon: "arrow.down.circle.fill", disabled: loading || input.isEmpty) {
                        loadPlaylist()
                    }
                } else {
                    TextField("歌名 / 歌手", text: $keyword)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.ink)
                        .submitLabel(.search)
                        .onSubmit { searchSongs() }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(Theme.panelRaised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Theme.hairline, lineWidth: 1)
                        )
                    primaryButton(title: "搜索 QQ 音乐", icon: "magnifyingglass", disabled: loading || keyword.isEmpty) {
                        searchSongs()
                    }
                }
            }
        }
    }

    private func primaryButton(title: String, icon: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(Theme.accent.opacity(disabled ? 0.35 : 1), in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

    private func loadPlaylist() {
        guard let id = QQMusicAPI.playlistID(from: input) else {
            message = "链接里没有 disstid（例：https://y.qq.com/n/ryqq/playlist/8736574839）"
            return
        }
        loading = true
        message = nil
        Task { @MainActor in
            do {
                let list = try await QQMusicAPI.shared.playlist(disstid: id)
                results = list
                loading = false
                if list.isEmpty { message = "歌单为空或私密" }
            } catch {
                loading = false
                message = error.localizedDescription
            }
        }
    }

    private func searchSongs() {
        let q = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        loading = true
        message = nil
        Task { @MainActor in
            do {
                results = try await QQMusicAPI.shared.search(q)
                loading = false
                if results.isEmpty { message = "没有结果" }
            } catch {
                loading = false
                message = error.localizedDescription
            }
        }
    }

    private func loadMyLists() {
        guard AppConfig.qqLoggedIn else {
            message = "先在「设置」里填会员 Cookie"
            return
        }
        loading = true
        Task { @MainActor in
            do {
                myLists = try await QQMusicAPI.shared.myPlaylists(uin: AppConfig.qqUIN)
                loading = false
                if myLists.isEmpty { message = "没读到歌单（接口可能变动，可直接粘贴歌单链接）" }
            } catch {
                loading = false
                message = error.localizedDescription
            }
        }
    }
}
