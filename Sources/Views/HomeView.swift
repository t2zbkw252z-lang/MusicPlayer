import SwiftUI

/// 首页：不用登录，打开就有音乐。
/// 今日推荐歌单 / 热歌榜 / 新歌速递 / QQ 热歌榜 / 酷狗 TOP500，
/// 每块独立加载、独立失败、独立重试；先渲染上次缓存，再后台刷新。
struct HomeView: View {
    @EnvironmentObject private var player: PlayerEngine
    /// 本地唱片架入口（底栏不再放本地 tab，从首页卡片进）
    var onOpenLibrary: () -> Void = {}
    @ObservedObject private var library = LocalLibrary.shared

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

    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = FV.TypeSize.screenTitle
    @ScaledMetric(relativeTo: .footnote) private var dateSize: CGFloat = 13
    @ScaledMetric(relativeTo: .title2) private var sectionSize: CGFloat = FV.TypeSize.section
    @ScaledMetric(relativeTo: .footnote) private var moreSize: CGFloat = 13

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                libraryCard
                playlistSection
                chartSection(title: "热歌榜", subtitle: "网易云", state: hot) { await loadHot() }
                newSongsSection
                chartSection(title: "QQ 热歌榜", subtitle: "QQ 音乐", state: qqHot) { await loadQQHot() }
                chartSection(title: "酷狗 TOP500", subtitle: "酷狗", state: kugouTop) { await loadKugouTop() }
            }
            .padding(.horizontal, Theme.pagePadding)
            .padding(.top, 10)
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
                .presentationCornerRadius(FV.Radius.picture)
                .presentationBackground { FVGround() }
        }
    }

    // MARK: - 头部

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            FVKicker(text: "\(dateText) · \(greeting)")
            Text("今日推荐")
                .font(FV.font(heroSize, .medium))
                .foregroundStyle(FV.text)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Text("不用登录，打开就有歌")
                .font(FV.font(FV.TypeSize.body))
                .foregroundStyle(FV.textSecondary)
        }
        .padding(.leading, FV.Space.sm)
        .accessibilityElement(children: .combine)
    }

    /// 本地唱片架：面纱行，点进本地页（导入 / 播放本地文件）
    private var libraryCard: some View {
        Button(action: onOpenLibrary) {
            HStack(spacing: 14) {
                VinylDisc(artworkURL: nil, size: 48)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    FVKicker(text: "本地音乐")
                    Text("我的唱片架")
                        .font(FV.font(FV.TypeSize.navTitle, .medium))
                        .foregroundStyle(FV.text)
                    Text(library.tracks.isEmpty
                         ? "导入文件，随时听"
                         : "共 \(library.tracks.count) 首")
                        .font(FV.font(FV.TypeSize.caption))
                        .foregroundStyle(FV.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(FV.textLabel)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .frame(minHeight: FV.minTouch)
            .veil()
            .contentShape(RoundedRectangle(cornerRadius: FV.Radius.veil, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("本地音乐，我的唱片架\(library.tracks.isEmpty ? "" : "，共 \(library.tracks.count) 首")")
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
                            .font(FV.font(FV.TypeSize.chip, .medium))
                            .foregroundStyle(FV.text)
                            .padding(.horizontal, 16)
                            .frame(height: FV.chipHeight)
                            .frame(minHeight: FV.minTouch)
                            .background(FV.veil, in: Capsule())
                            .overlay(Capsule().strokeBorder(FV.chipOutline, lineWidth: 1))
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
                VStack(spacing: FV.Space.gap) {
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
                .font(FV.font(sectionSize, .medium))
                .foregroundStyle(FV.text)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Text(subtitle)
                .font(FV.font(FV.TypeSize.body))
                .foregroundStyle(FV.textSecondary)
        }
        .padding(.leading, FV.Space.sm)
        .accessibilityElement(children: .combine)
    }

    private var sectionLoading: some View {
        // 面纱骨架：三行占位，呼吸式明暗（降低动态效果时静止）
        VStack(spacing: FV.Space.gap) {
            ForEach(0..<3, id: \.self) { _ in
                SkeletonVeil(height: 76)
            }
        }
        .accessibilityLabel("加载中")
    }

    private func sectionFailed(retry: @escaping () async -> Void) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .foregroundStyle(FV.textLabel)
                .accessibilityHidden(true)
            Text("这一块没加载出来")
                .font(FV.font(FV.TypeSize.body))
                .foregroundStyle(FV.textSecondary)
            Spacer()
            Button {
                Task { await retry() }
            } label: {
                Text("重试")
                    .font(FV.font(FV.TypeSize.chip, .medium))
                    .foregroundStyle(FV.text)
                    .padding(.horizontal, 16)
                    .frame(height: FV.chipHeight)
                    .frame(minHeight: FV.minTouch)
                    .background(FV.veil, in: Capsule())
                    .overlay(Capsule().strokeBorder(FV.chipOutline, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 76)
        .veil()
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
                        .font(FV.font(badgeSize, .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(FV.pictureScrim.opacity(0.55), in: Capsule())
                        .padding(8)
                    }
                }
                Text(playlist.title)
                    .font(FV.font(titleSize, .medium))
                    .foregroundStyle(FV.text)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.leading)
                if let subtitle = playlist.subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(FV.font(subtitleSize))
                        .foregroundStyle(FV.textSecondary)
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
                ArtworkImage(url: url, targetSize: cardSize)
            } else {
                ZStack {
                    FV.veil
                    VinylDisc(artworkURL: nil, size: cardSize * 0.62)
                }
            }
        }
        .frame(width: cardSize, height: cardSize)
        .clipShape(RoundedRectangle(cornerRadius: FV.Radius.picture, style: .continuous))
        .pictureOutline(radius: FV.Radius.picture)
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
                        ArtworkImage(url: url, targetSize: cardSize)
                            .frame(width: cardSize, height: cardSize)
                            .clipShape(RoundedRectangle(cornerRadius: FV.Radius.tile, style: .continuous))
                    } else {
                        VinylDisc(artworkURL: nil, size: cardSize)
                    }
                    if isCurrent {
                        RoundedRectangle(cornerRadius: FV.Radius.tile, style: .continuous)
                            .fill(FV.pictureScrim.opacity(0.45))
                            .frame(width: cardSize, height: cardSize)
                        Image(systemName: "waveform")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(FV.text)
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: FV.Radius.tile, style: .continuous)
                        .strokeBorder(isCurrent ? Color.white : FV.pictureOutline,
                                      lineWidth: 1)
                )
                Text(track.title)
                    .font(FV.font(titleSize, .medium))
                    .foregroundStyle(FV.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(track.subtitle)
                    .font(FV.font(subtitleSize))
                    .foregroundStyle(FV.textSecondary)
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
                .font(FV.font(rankSize, .medium))
                .foregroundStyle(rank <= 3 ? FV.text : FV.textLabel)
                .frame(width: 30)
                .accessibilityHidden(true)

            ZStack {
                if let url = track.artworkURL {
                    ArtworkImage(url: url, targetSize: 56)
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: FV.Radius.thumb, style: .continuous))
                        .pictureOutline(radius: FV.Radius.thumb)
                } else {
                    VinylDisc(artworkURL: nil, size: 56)
                }
                if isCurrent {
                    RoundedRectangle(cornerRadius: FV.Radius.thumb, style: .continuous)
                        .fill(FV.pictureScrim.opacity(0.45))
                        .frame(width: 56, height: 56)
                    Image(systemName: isPlaying ? "waveform" : "pause.fill")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(FV.text)
                }
            }
            .frame(width: 56, height: 56)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(FV.font(titleSize, .medium))
                    .foregroundStyle(FV.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(track.subtitle)
                    .font(FV.font(subtitleSize))
                    .foregroundStyle(FV.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }

            Spacer(minLength: 6)

            Text(track.durationText)
                .font(FV.font(durationSize, .medium))
                .monospacedDigit()
                .foregroundStyle(FV.textLabel)
        }
        .padding(.leading, 10)
        .padding(.trailing, 18)
        .padding(.vertical, 10)
        .frame(minHeight: FV.minTouch)
        .veil(opacity: isCurrent ? 0.17 : 0.10)
        .contentShape(RoundedRectangle(cornerRadius: FV.Radius.veil, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("第 \(rank) 名，\(track.title)，\(track.subtitle)")
        .accessibilityValue(isCurrent ? (isPlaying ? "正在播放" : "已暂停") : "")
    }
}
