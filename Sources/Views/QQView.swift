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
        var title: String { self == .playlist ? "歌单" : "搜索" }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if AppConfig.qqLoggedIn {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
                            Text("已登录  uin \(AppConfig.qqUIN)")
                                .font(.footnote)
                            Spacer()
                            Text(AppConfig.qqQuality.title)
                                .font(.caption2)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.white.opacity(0.1), in: Capsule())
                        }
                    } else {
                        Label("未填 Cookie：只能搜歌，不能取会员音质", systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }

                Section("取歌单") {
                    Picker("方式", selection: $mode) {
                        ForEach(Mode.allCases) { m in Text(m.title).tag(m) }
                    }
                    .pickerStyle(.segmented)

                    if mode == .playlist {
                        TextField("粘贴歌单链接或 disstid", text: $input)
                            .textFieldStyle(.plain)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button {
                            loadPlaylist()
                        } label: {
                            Label("载入歌单", systemImage: "arrow.down.circle")
                        }
                        .disabled(loading || input.isEmpty)
                    } else {
                        TextField("歌名 / 歌手", text: $keyword)
                            .textFieldStyle(.plain)
                            .submitLabel(.search)
                            .onSubmit { searchSongs() }
                        Button {
                            searchSongs()
                        } label: {
                            Label("搜索 QQ 音乐", systemImage: "magnifyingglass")
                        }
                        .disabled(loading || keyword.isEmpty)
                    }

                    if loading { HStack { ProgressView(); Text("处理中…").font(.footnote) } }

                    if let message {
                        Text(message).font(.footnote).foregroundStyle(.orange)
                    }
                }

                if !myLists.isEmpty {
                    Section("我的歌单") {
                        ForEach(myLists) { item in
                            Button {
                                input = item.id
                                loadPlaylist()
                            } label: {
                                Label(item.name, systemImage: "music.note.list")
                            }
                        }
                    }
                }

                if !results.isEmpty {
                    Section("\(results.count) 首") {
                        ForEach(results) { track in
                            Button {
                                player.play(track, in: results)
                            } label: {
                                TrackRow(track: track)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("QQ 音乐")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        loadMyLists()
                    } label: {
                        Image(systemName: "person.crop.circle")
                    }
                }
            }
            .refreshable { loadMyLists() }
        }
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
