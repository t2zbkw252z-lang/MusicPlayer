import SwiftUI

extension Notification.Name {
    static let mpImportMusic = Notification.Name("mp.importMusic")
}

enum AppTab: String, CaseIterable, Identifiable {
    case home, library, search, queue, stats, settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "首页"
        case .library: return "本地"
        case .search: return "搜索"
        case .queue: return "队列"
        case .stats: return "统计"
        case .settings: return "设置"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house"
        case .library: return "opticaldisc"
        case .search: return "magnifyingglass"
        case .queue: return "list.bullet"
        case .stats: return "chart.bar"
        case .settings: return "gearshape"
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var player: PlayerEngine
    @State private var tab: AppTab = .home
    @State private var showNowPlaying = false
    @State private var drawerOpen = false
    @State private var toast: String? = nil

    @ScaledMetric(relativeTo: .footnote) private var toastFontSize: CGFloat = 13

    var body: some View {
        ZStack {
            CanvasBackground()

            Group {
                switch tab {
                case .home: HomeView(onOpenLibrary: { tab = .library })
                case .library: LibraryView()
                case .search: SearchView()
                case .queue: QueueView()
                case .stats: StatsView()
                case .settings: SettingsView(onQuickAction: handleTile)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .overlay {
            if drawerOpen {
                Color.black.opacity(0.001)
                    .ignoresSafeArea()
                    .onTapGesture { drawerOpen = false }
            }
        }
        .overlay(alignment: .top) {
            if let toast {
                Text(toast)
                    .font(FV.font(toastFontSize, .medium))
                    .foregroundStyle(FV.text)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(FV.groundFoot.opacity(0.88), in: Capsule())
                    .overlay(Capsule().strokeBorder(FV.chipOutline, lineWidth: 1))
                    .padding(.top, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 10) {
                if player.current != nil {
                    MiniPlayer { showNowPlaying = true }
                        .padding(.horizontal, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                LiquidGlassTabBar(
                    selection: Binding(
                        get: { Self.barTabs.firstIndex(of: tab) ?? -1 },
                        set: { if Self.barTabs.indices.contains($0) { tab = Self.barTabs[$0] } }
                    ),
                    drawerOpen: $drawerOpen,
                    tabs: Self.barTabs.map { (icon: $0.icon, title: $0.title) },
                    tiles: Self.drawerTiles,
                    onTile: handleTile,
                    searchSelected: tab == .search,
                    onSearch: { tab = .search }
                )
            }
            .animation(FV.Motion.enter, value: player.current?.id)
        }
        .sheet(isPresented: $showNowPlaying) {
            NowPlayingView()
                .environmentObject(player)
                .presentationDragIndicator(.hidden)
                // 播放器是圆角卡片式 sheet：顶角大圆角
                .presentationCornerRadius(FV.Radius.picture)
                .presentationBackground { FVGround() }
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
        .tint(FV.text)
    }

    /// 底栏四 tab；本地从首页卡片进，搜索是右侧圆钮
    static let barTabs: [AppTab] = [.home, .queue, .stats, .settings]

    // MARK: - 快捷动作（长按搜索钮的抽屉 + 设置页卡片，全部接真实功能）

    static let drawerTiles: [(icon: String, name: String)] = [
        ("square.and.arrow.down", "导入"),
        ("qrcode.viewfinder", "扫码登录"),
        ("heart", "我喜欢"),
        ("shuffle", "随机"),
        ("repeat", "循环"),
        ("playpause", "播放暂停"),
        ("forward.fill", "下一首"),
        ("trash", "清空统计"),
    ]

    private func handleTile(_ i: Int) {
        switch i {
        case 0:
            tab = .library
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                NotificationCenter.default.post(name: .mpImportMusic, object: nil)
            }
        case 1:
            tab = .settings
            showToast("在「账号」里扫码登录")
        case 2:
            let favs = Favorites.shared.tracks
            if let first = favs.first {
                player.play(first, in: favs)
                showNowPlaying = true
            } else {
                showToast("还没有喜欢的歌，播放页点爱心收藏")
            }
        case 3:
            player.toggleShuffle()
            showToast(player.shuffle ? "随机播放开" : "随机播放关")
        case 4:
            player.cycleRepeat()
            showToast(player.repeatMode.title)
        case 5:
            if player.current != nil {
                player.toggle()
            } else {
                showToast("先选一首歌播放")
            }
        case 6:
            if player.current != nil {
                player.next()
            } else {
                showToast("先选一首歌播放")
            }
        case 7:
            ListeningStats.shared.reset()
            showToast("统计已清空")
        default:
            break
        }
    }

    private func showToast(_ text: String) {
        withAnimation(.open) { toast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            withAnimation(.open) { toast = nil }
        }
    }
}

struct MiniPlayer: View {
    @EnvironmentObject private var player: PlayerEngine
    var onTap: () -> Void

    @State private var tint: Color? = nil

    @ScaledMetric(relativeTo: .subheadline) private var titleSize: CGFloat = 14
    @ScaledMetric(relativeTo: .caption) private var subtitleSize: CGFloat = 12

    var body: some View {
        HStack(spacing: 12) {
            SpinningVinyl(
                artworkURL: player.current?.artworkURL,
                size: 44,
                spinning: player.isPlaying
            )
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(player.current?.title ?? "")
                    .font(FV.font(titleSize, .medium))
                    .foregroundStyle(FV.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(player.current?.subtitle ?? "")
                    .font(FV.font(subtitleSize))
                    .foregroundStyle(FV.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }

            Spacer(minLength: 4)

            if player.isLoading {
                ProgressView()
                    .tint(FV.text)
                    .scaleEffect(0.85)
            }

            MorphPlayButton(
                isPlaying: player.isPlaying,
                isLoading: player.isLoading,
                diameter: 42,
                glyph: 15
            ) { player.toggle() }

            Button {
                player.next()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(FV.text)
                    .frame(width: Theme.minTouch, height: Theme.minTouch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("下一首")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background {
            // 面纱圆角卡：深蓝底透一点封面色，和播放页氛围呼应
            ZStack {
                RoundedRectangle(cornerRadius: FV.Radius.veil, style: .continuous)
                    .fill(FV.groundFoot.opacity(0.78))
                RoundedRectangle(cornerRadius: FV.Radius.veil, style: .continuous)
                    .fill(FV.veilCurrent)
                if let tint {
                    RoundedRectangle(cornerRadius: FV.Radius.veil, style: .continuous)
                        .fill(tint.opacity(0.10))
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: FV.Radius.veil, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [FV.keylineTop, FV.keylineFoot],
                                   startPoint: .top, endPoint: .bottom),
                    lineWidth: 1
                )
        )
        .overlay(alignment: .bottom) {
            // 底部细进度线
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(FV.progressTrack)
                    Capsule()
                        .fill(FV.capsule)
                        .frame(width: geo.size.width * progress)
                }
            }
            .frame(height: 3)
            .padding(.horizontal, 22)
            .offset(y: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: FV.Radius.veil, style: .continuous))
        .onTapGesture { onTap() }
        .task(id: player.current?.artworkURL) {
            guard let url = player.current?.artworkURL else {
                tint = nil
                return
            }
            let color = await CoverColor.color(for: url)
            if player.current?.artworkURL == url {
                withAnimation(FV.Motion.crossfade) { tint = color }
            }
        }
    }

    private var progress: CGFloat {
        guard player.duration > 0 else { return 0 }
        return min(1, max(0, player.currentTime / player.duration))
    }
}
