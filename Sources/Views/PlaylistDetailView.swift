import SwiftUI

/// 歌单详情：封面 + 标题 + 播放全部 + 曲目列表（点歌以整个歌单为队列）
struct PlaylistDetailView: View {
    let playlist: Playlist
    /// 流态形变期间隐藏头部封面（hero 层接管，落定后恢复）
    var artworkHidden: Bool = false
    /// 列表底部留白：overlay 呈现时详情在 MiniPlayer/底栏之下，
    /// 留足空间让最后几行能滚出遮挡区
    var bottomInset: CGFloat = 28
    /// 流态形变时列表内容的上浮偏移（头部不偏移，hero 落点才对得齐）
    var contentOffsetY: CGFloat = 0
    /// 流态形变打开期间延迟挂载曲目列表：只渲染骨架占位，
    /// 落定后再全量挂载，避免形变逐帧 diff/合成几百行列表卡顿，
    /// 也避免曲目数据中途到达时列表突然挂载造成跳动
    var listDeferred: Bool = false
    /// overlay 呈现时的关闭回调；nil 时走 sheet dismiss
    var onClose: (() -> Void)? = nil
    @EnvironmentObject private var player: PlayerEngine
    @Environment(\.dismiss) private var dismiss

    @State private var tracks: [Track] = []
    @State private var loading = true
    @State private var failed = false

    @ScaledMetric(relativeTo: .title2) private var titleSize: CGFloat = 22
    @ScaledMetric(relativeTo: .footnote) private var metaSize: CGFloat = 13
    @ScaledMetric(relativeTo: .subheadline) private var playSize: CGFloat = 15

    var body: some View {
        // 背景走 .background：作 ZStack 子视图会撑满屏，
        // 头部封面/关闭钮顶进状态栏（形变落点也随之偏移）
        VStack(spacing: 0) {
            header
            content
                .offset(y: contentOffsetY)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background { CanvasBackground() }
        .overlay(alignment: .topTrailing) {
            Button {
                if let onClose { onClose() } else { dismiss() }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 38, height: 38)
                    .background(Theme.panelRaised, in: Circle())
                    .overlay(Circle().stroke(Theme.hairline, lineWidth: 1))
                    .frame(width: Theme.minTouch, height: Theme.minTouch)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(.trailing, 15)
            .padding(.top, 11)
            .accessibilityLabel("关闭歌单")
        }
        .task { await load() }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            artwork
            VStack(alignment: .leading, spacing: 6) {
                Text(playlist.title)
                    .font(.system(size: titleSize, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)
                Text(metaText)
                    .font(.system(size: metaSize))
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(2)
                // 播放全部按钮预留高度：曲目数据到达时不把头部顶跳
                if !failed {
                    Button {
                        if let first = tracks.first { player.play(first, in: tracks) }
                    } label: {
                        Label("播放全部", systemImage: "play.fill")
                            .font(.system(size: playSize, weight: .bold))
                            .foregroundStyle(Theme.onAccent)
                            .padding(.horizontal, 18)
                            .frame(minHeight: Theme.minTouch)
                            .background(Theme.accent, in: Capsule())
                            .shadow(color: Theme.accent.opacity(0.35), radius: 10, y: 4)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                    .opacity(tracks.isEmpty ? 0 : 1)
                    .disabled(tracks.isEmpty)
                    .accessibilityLabel("播放全部，共 \(tracks.count) 首")
                    .accessibilityHidden(tracks.isEmpty)
                }
            }
            Spacer(minLength: 30)
        }
        .padding(.horizontal, 20)
        .padding(.top, 26)
        .padding(.bottom, 16)
    }

    private var artwork: some View {
        Group {
            if let url = playlist.artworkURL {
                CachedArtworkImage(url: url) { Theme.accentSoft }
            } else {
                ZStack {
                    Theme.accentSoft
                    VinylDisc(artworkURL: nil, size: 72)
                }
            }
        }
        .frame(width: 116, height: 116)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.14), radius: 14, y: 7)
        .opacity(artworkHidden ? 0 : 1)
        .accessibilityHidden(true)
    }

    private var metaText: String {
        var parts = [playlist.sourceLabel]
        if let count = playlist.trackCount { parts.append("\(count) 首") }
        if let plays = playlist.playCountText { parts.append("播放 \(plays)") }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var content: some View {
        if listDeferred {
            skeletonRows
        } else if loading {
            VStack(spacing: 12) {
                ProgressView().tint(Theme.accent)
                Text("载入歌单…")
                    .font(.system(size: metaSize))
                    .foregroundStyle(Theme.ink2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if failed {
            VStack(spacing: 14) {
                EmptyStateView(title: "歌单没加载出来", message: "网络或接口暂时不通，稍后再试")
                Button {
                    Task { await load() }
                } label: {
                    Text("重试")
                        .font(.system(size: playSize, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 22)
                        .frame(minHeight: Theme.minTouch)
                        .background(Theme.accentSoft, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(tracks) { track in
                        Button {
                            player.play(track, in: tracks)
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
                .padding(.horizontal, Theme.pagePadding)
                .padding(.bottom, bottomInset)
            }
        }
    }

    /// 形变期间的骨架占位行：纯色块零图片零手势，落定后换真列表
    private var skeletonRows: some View {
        VStack(spacing: 8) {
            ForEach(0..<6, id: \.self) { _ in
                RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                    .fill(Theme.panel)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                            .stroke(Theme.hairline, lineWidth: 1)
                    )
                    .frame(height: 64)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.pagePadding)
        .padding(.bottom, bottomInset)
        .accessibilityHidden(true)
    }

    @MainActor private func load() async {
        loading = true
        failed = false
        do {
            switch playlist.source {
            case .netease:
                guard let id = playlist.neteaseID else { throw AppError("歌单 id 缺失") }
                let (_, list) = try await NetEaseAPI.shared.playlistDetail(id: id, limit: 200)
                tracks = list
            case .qq:
                guard let disstid = playlist.qqDisstid else { throw AppError("歌单 id 缺失") }
                tracks = try await QQMusicAPI.shared.playlist(disstid: disstid)
            case .kugou:
                throw AppError("酷狗歌单暂不支持打开")
            }
            if tracks.isEmpty { failed = true }
        } catch {
            failed = true
        }
        loading = false
    }
}
