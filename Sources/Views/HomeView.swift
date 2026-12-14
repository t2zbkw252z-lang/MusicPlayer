import SwiftUI

/// 首页：不用登录，打开就有音乐。
/// 今日推荐歌单 / 热歌榜 / 新歌速递 / QQ 热歌榜 / 酷狗 TOP500，
/// 每块独立加载、独立失败、独立重试；先渲染上次缓存，再后台刷新。
struct HomeView: View {
    @EnvironmentObject private var player: PlayerEngine
    /// 本地入口（底栏去掉本地 tab 后从这里进）
    var onOpenLibrary: () -> Void = {}

    private enum SectionState<T> {
        case loading
        case loaded(T)
        case failed
    }

    @State private var playlists: SectionState<[Playlist]> = .loading
    @State private var hot: SectionState<[Track]> = .loading
    @State private var newSongs: SectionState<[Track]> = .loading
    @State private var qqHot: SectionState<[Track]> = .loading
    @State private var kugouTop: SectionState<[Track]> = .loading
    @State private var openedPlaylist: Playlist?
    @State private var started = false

    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 32
    @ScaledMetric(relativeTo: .footnote) private var dateSize: CGFloat = 13
    @ScaledMetric(relativeTo: .headline) private var sectionSize: CGFloat = 17
    @ScaledMetric(relativeTo: .footnote) private var moreSize: CGFloat = 13

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                header
                libraryEntry
                playlistSection
                chartSection(title: "热歌榜", subtitle: "网易云", state: hot) { await loadHot() }
                newSongsSection
                chartSection(title: "QQ 热歌榜", subtitle: "QQ 音乐", state: qqHot) { await loadQQHot() }
                chartSection(title: "酷狗 TOP500", subtitle: "酷狗", state: kugouTop) { await loadKugouTop() }
            }
            .padding(.horizontal, Theme.pagePadding)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .refreshable { await loadAll() }
        .task {
            guard !started else { return }
            started = true
            seedFromCache()
            await loadAll()
        }
        .sheet(item: $openedPlaylist) { playlist in
            PlaylistDetailView(playlist: playlist)
                .environmentObject(player)
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - 头部

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(dateText) · \(greeting)")
                .font(.system(size: dateSize, weight: .medium))
                .foregroundStyle(Theme.ink2)
            Text("今日推荐")
                .font(.system(size: heroSize, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Text("不用登录，打开就有歌")
                .font(.system(size: dateSize))
                .foregroundStyle(Theme.ink2)
        }
        .accessibilityElement(children: .combine)
    }

    /// 本地音乐入口：与榜单行同款面板，点进原来的本地页
    private var libraryEntry: some View {
        Button(action: onOpenLibrary) {
            HStack(spacing: 13) {
                ZStack {
                    Circle().fill(Theme.accentSoft)
                    Image(systemName: "opticaldisc.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                }
                .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text("本地音乐")
                        .font(.system(size: sectionSize, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                    Text("导入的歌都在这里")
                        .font(.system(size: moreSize))
                        .foregroundStyle(Theme.ink2)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.ink3)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(minHeight: Theme.minTouch)
            .background(Theme.panel,
                        in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("本地音乐，导入的歌都在这里")
    }

    private var dateText: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return f.string(from: Date())
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<9: return "早上好"
        case 9..<12: return "上午好"
        case 12..<14: return "中午好"
        case 14..<18: return "下午好"
        case 18..<23: return "晚上好"
        default: return "夜深了"
        }
    }

    // MARK: - 推荐歌单

    private var playlistSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title: "推荐歌单", subtitle: "网易云")
            switch playlists {
            case .loading:
                sectionLoading
            case .failed:
                sectionFailed { await loadPlaylists() }
            case .loaded(let list):
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(list) { playlist in
                            PlaylistCard(playlist: playlist) {
                                openedPlaylist = playlist
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollClipDisabled()
            }
        }
    }

    // MARK: - 新歌速递

    private var newSongsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title: "新歌速递", subtitle: "网易云")
            switch newSongs {
            case .loading:
                sectionLoading
            case .failed:
                sectionFailed { await loadNewSongs() }
            case .loaded(let list):
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(list) { track in
                            NewSongCard(
                                track: track,
                                isCurrent: player.current?.id == track.id
                            ) {
                                player.play(track, in: list)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollClipDisabled()
            }
        }
    }

    // MARK: - 榜单（名次列表）

    private func chartSection(
        title: String,
        subtitle: String,
        state: SectionState<[Track]>,
        retry: @escaping () async -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom, spacing: 8) {
                sectionHeader(title: title, subtitle: subtitle)
                Spacer()
                if case .loaded(let list) = state, !list.isEmpty {
                    Button {
                        if let first = list.first { player.play(first, in: list) }
                    } label: {
                        Label("播放全部", systemImage: "play.fill")
                            .font(.system(size: moreSize, weight: .semibold))
                            .foregroundStyle(Theme.onAccent)
                            .padding(.horizontal, 14)
                            .frame(minHeight: Theme.minTouch)
                            .background(Theme.accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("播放全部\(title)")
                }
            }
            switch state {
            case .loading:
                sectionLoading
            case .failed:
                sectionFailed(retry: retry)
            case .loaded(let list):
                VStack(spacing: 8) {
                    ForEach(Array(list.prefix(10).enumerated()), id: \.element.id) { index, track in
                        Button {
                            player.play(track, in: list)
                        } label: {
                            RankedTrackRow(
                                rank: index + 1,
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
    }

    // MARK: - 通用小件

    private func sectionHeader(title: String, subtitle: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.system(size: sectionSize, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Text(subtitle)
                .font(.system(size: moreSize))
                .foregroundStyle(Theme.ink3)
        }
        .accessibilityElement(children: .combine)
    }

    private var sectionLoading: some View {
        HStack(spacing: 10) {
            ProgressView().tint(Theme.accent)
            Text("加载中…")
                .font(.system(size: moreSize))
                .foregroundStyle(Theme.ink2)
        }
        .frame(maxWidth: .infinity, minHeight: 72)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    private func sectionFailed(retry: @escaping () async -> Void) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .foregroundStyle(Theme.ink3)
                .accessibilityHidden(true)
            Text("这一块没加载出来")
                .font(.system(size: moreSize))
                .foregroundStyle(Theme.ink2)
            Spacer()
            Button {
                Task { await retry() }
            } label: {
                Text("重试")
                    .font(.system(size: moreSize, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 16)
                    .frame(minHeight: Theme.minTouch)
                    .background(Theme.accentSoft, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 72)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
    }

    // MARK: - 加载

    @MainActor private func seedFromCache() {
        guard let cache = HomeService.loadCache() else { return }
        if !cache.playlists.isEmpty { playlists = .loaded(cache.playlists) }
        if !cache.hot.isEmpty { hot = .loaded(cache.hot) }
        if !cache.newSongs.isEmpty { newSongs = .loaded(cache.newSongs) }
        if !cache.qqHot.isEmpty { qqHot = .loaded(cache.qqHot) }
        if !cache.kugouTop.isEmpty { kugouTop = .loaded(cache.kugouTop) }
    }

    @MainActor private func loadAll() async {
        async let a: Void = loadPlaylists()
        async let b: Void = loadHot()
        async let c: Void = loadNewSongs()
        async let d: Void = loadQQHot()
        async let e: Void = loadKugouTop()
        _ = await (a, b, c, d, e)
        persistCache()
    }

    @MainActor private func loadPlaylists() async {
        do { playlists = .loaded(try await HomeService.fetchPlaylists()) }
        catch { if case .loading = playlists { playlists = .failed } }
    }

    @MainActor private func loadHot() async {
        do { hot = .loaded(try await HomeService.fetchHot()) }
        catch { if case .loading = hot { hot = .failed } }
    }

    @MainActor private func loadNewSongs() async {
        do { newSongs = .loaded(try await HomeService.fetchNewSongs()) }
        catch { if case .loading = newSongs { newSongs = .failed } }
    }

    @MainActor private func loadQQHot() async {
        do { qqHot = .loaded(try await HomeService.fetchQQHot()) }
        catch { if case .loading = qqHot { qqHot = .failed } }
    }

    @MainActor private func loadKugouTop() async {
        do { kugouTop = .loaded(try await HomeService.fetchKugouTop()) }
        catch { if case .loading = kugouTop { kugouTop = .failed } }
    }

    /// 只把成功区块写进缓存，失败区块保留旧缓存
    @MainActor private func persistCache() {
        var payload = HomeService.loadCache() ?? HomeService.Payload()
        if case .loaded(let v) = playlists { payload.playlists = v }
        if case .loaded(let v) = hot { payload.hot = v }
        if case .loaded(let v) = newSongs { payload.newSongs = v }
        if case .loaded(let v) = qqHot { payload.qqHot = v }
        if case .loaded(let v) = kugouTop { payload.kugouTop = v }
        payload.savedAt = Date()
        HomeService.saveCache(payload)
    }
}

// MARK: - 歌单卡片

private struct PlaylistCard: View {
    let playlist: Playlist
    var onTap: () -> Void

    @ScaledMetric(relativeTo: .body) private var cardSize: CGFloat = 132
    @ScaledMetric(relativeTo: .subheadline) private var titleSize: CGFloat = 14
    @ScaledMetric(relativeTo: .caption) private var subtitleSize: CGFloat = 12
    @ScaledMetric(relativeTo: .caption2) private var badgeSize: CGFloat = 11

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .bottomLeading) {
                    artwork
                    if let count = playlist.playCountText {
                        HStack(spacing: 3) {
                            Image(systemName: "headphones")
                            Text(count)
                        }
                        .font(.system(size: badgeSize, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.45), in: Capsule())
                        .padding(8)
                    }
                }
                Text(playlist.title)
                    .font(.system(size: titleSize, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.leading)
                if let subtitle = playlist.subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: subtitleSize))
                        .foregroundStyle(Theme.ink2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .frame(width: cardSize, alignment: .leading)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("歌单 \(playlist.title)\(playlist.trackCount.map { "，共 \($0) 首" } ?? "")")
    }

    private var artwork: some View {
        Group {
            if let url = playlist.artworkURL {
                CachedArtworkImage(url: url) { Theme.accentSoft }
            } else {
                ZStack {
                    Theme.accentSoft
                    VinylDisc(artworkURL: nil, size: cardSize * 0.62)
                }
            }
        }
        .frame(width: cardSize, height: cardSize)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.10), radius: 10, y: 5)
        .accessibilityHidden(true)
    }
}

// MARK: - 新歌卡片

private struct NewSongCard: View {
    let track: Track
    var isCurrent: Bool
    var onTap: () -> Void

    @ScaledMetric(relativeTo: .body) private var cardSize: CGFloat = 104
    @ScaledMetric(relativeTo: .subheadline) private var titleSize: CGFloat = 13.5
    @ScaledMetric(relativeTo: .caption) private var subtitleSize: CGFloat = 12

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 7) {
                ZStack {
                    if let url = track.artworkURL {
                        CachedArtworkImage(url: url) { Theme.accentSoft }
                        .frame(width: cardSize, height: cardSize)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    } else {
                        VinylDisc(artworkURL: nil, size: cardSize)
                    }
                    if isCurrent {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.black.opacity(0.35))
                            .frame(width: cardSize, height: cardSize)
                        Image(systemName: "waveform")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(isCurrent ? Theme.accent : Theme.hairline,
                                lineWidth: isCurrent ? 2 : 1)
                )
                Text(track.title)
                    .font(.system(size: titleSize, weight: isCurrent ? .bold : .semibold))
                    .foregroundStyle(isCurrent ? Theme.accent : Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(track.subtitle)
                    .font(.system(size: subtitleSize))
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(width: cardSize, alignment: .leading)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(track.title)，\(track.subtitle)\(isCurrent ? "，正在播放" : "")")
    }
}

// MARK: - 榜单行

private struct RankedTrackRow: View {
    let rank: Int
    let track: Track
    var isCurrent: Bool
    var isPlaying: Bool

    @ScaledMetric(relativeTo: .title3) private var rankSize: CGFloat = 19
    @ScaledMetric(relativeTo: .subheadline) private var titleSize: CGFloat = 15
    @ScaledMetric(relativeTo: .caption) private var subtitleSize: CGFloat = 12.5
    @ScaledMetric(relativeTo: .caption) private var durationSize: CGFloat = 12

    var body: some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.system(size: rankSize, weight: .bold, design: .rounded))
                .foregroundStyle(rank <= 3 ? Theme.accent : Theme.ink3)
                .frame(width: 30)
                .accessibilityHidden(true)

            ZStack {
                if let url = track.artworkURL {
                    CachedArtworkImage(url: url) { Theme.accentSoft }
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                } else {
                    VinylDisc(artworkURL: nil, size: 48)
                }
                if isCurrent {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(Color.black.opacity(0.35))
                        .frame(width: 48, height: 48)
                    Image(systemName: isPlaying ? "waveform" : "pause.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 48, height: 48)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(.system(size: titleSize, weight: isCurrent ? .bold : .semibold))
                    .foregroundStyle(isCurrent ? Theme.accent : Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(track.subtitle)
                    .font(.system(size: subtitleSize))
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }

            Spacer(minLength: 6)

            Text(track.durationText)
                .font(.system(size: durationSize, design: .monospaced))
                .foregroundStyle(Theme.ink3)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(minHeight: Theme.minTouch)
        .background(Theme.panel,
                    in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                .stroke(isCurrent ? Theme.accent.opacity(0.55) : Theme.hairline,
                        lineWidth: isCurrent ? 1.5 : 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("第 \(rank) 名，\(track.title)，\(track.subtitle)")
        .accessibilityValue(isCurrent ? (isPlaying ? "正在播放" : "已暂停") : "")
    }
}
