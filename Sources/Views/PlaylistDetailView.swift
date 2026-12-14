import SwiftUI

/// 歌单详情：封面 + 标题 + 播放全部 + 曲目列表（点歌以整个歌单为队列）
struct PlaylistDetailView: View {
    let playlist: Playlist
    @EnvironmentObject private var player: PlayerEngine
    @Environment(\.dismiss) private var dismiss

    @State private var tracks: [Track] = []
    @State private var loading = true
    @State private var failed = false

    @ScaledMetric(relativeTo: .title2) private var titleSize: CGFloat = 22
    @ScaledMetric(relativeTo: .footnote) private var metaSize: CGFloat = 13
    @ScaledMetric(relativeTo: .subheadline) private var playSize: CGFloat = 15

    var body: some View {
        ZStack {
            CanvasBackground()

            VStack(spacing: 0) {
                header
                content
            }
        }
        .overlay(alignment: .topTrailing) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(FV.text)
                    .frame(width: FV.glassButtonSize, height: FV.glassButtonSize)
                    .background(FV.glassButton, in: Circle())
                    .overlay(Circle().strokeBorder(FV.buttonOutline, lineWidth: 1))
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
                FVKicker(text: playlist.sourceLabel)
                Text(playlist.title)
                    .font(FV.font(titleSize, .medium))
                    .foregroundStyle(FV.text)
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)
                Text(metaText)
                    .font(FV.font(metaSize))
                    .foregroundStyle(FV.textSecondary)
                    .lineLimit(2)
                if !tracks.isEmpty {
                    Button {
                        if let first = tracks.first { player.play(first, in: tracks) }
                    } label: {
                        // 本屏唯一白胶囊：主动作
                        Text("播放全部")
                            .font(FV.font(FV.TypeSize.button, .medium))
                            .foregroundStyle(FV.onCapsule)
                            .padding(.horizontal, 28)
                            .frame(height: FV.primaryCapsuleHeight)
                            .background(FV.capsule, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                    .accessibilityLabel("播放全部，共 \(tracks.count) 首")
                }
            }
            Spacer(minLength: 30)
        }
        .padding(.horizontal, FV.Space.textMargin)
        .padding(.top, 26)
        .padding(.bottom, 16)
    }

    private var artwork: some View {
        Group {
            if let url = playlist.artworkURL {
                ArtworkImage(url: url, targetSize: 116)
            } else {
                ZStack {
                    FV.veil
                    VinylDisc(artworkURL: nil, size: 72)
                }
            }
        }
        .frame(width: 116, height: 116)
        .clipShape(RoundedRectangle(cornerRadius: FV.Radius.picture, style: .continuous))
        .pictureOutline(radius: FV.Radius.picture)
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
        if loading {
            VStack(spacing: 12) {
                ProgressView().tint(FV.text)
                Text("载入歌单…")
                    .font(FV.font(metaSize))
                    .foregroundStyle(FV.textSecondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if failed {
            VStack(spacing: 14) {
                EmptyStateView(title: "歌单没加载出来", message: "网络或接口暂时不通，稍后再试")
                Button {
                    Task { await load() }
                } label: {
                    Text("重试")
                        .font(FV.font(FV.TypeSize.chip, .medium))
                        .foregroundStyle(FV.text)
                        .padding(.horizontal, 22)
                        .frame(height: FV.chipHeight)
                        .frame(minHeight: FV.minTouch)
                        .background(FV.veil, in: Capsule())
                        .overlay(Capsule().strokeBorder(FV.chipOutline, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: FV.Space.gap) {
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
                .padding(.bottom, 28)
            }
        }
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
