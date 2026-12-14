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
        case .home: return "house.fill"
        case .library: return "opticaldisc.fill"
        case .search: return "magnifyingglass"
        case .queue: return "list.bullet"
        case .stats: return "chart.bar.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var player: PlayerEngine
    @State private var tab: AppTab = .home
    /// 底栏一条全宽胶囊五项：首页/队列/统计/设置/搜索（长按搜索开抽屉）；
    /// 本地从首页入口进，进本地页时底栏选中态停在上一个 tab。
    private static let barTabs: [AppTab] = [.home, .queue, .stats, .settings, .search]
    @State private var barIndex = 0
    @State private var showNowPlaying = false
    @State private var drawerOpen = false
    @State private var toast: String? = nil
    @State private var rootWidth: CGFloat = GlassLayout.referenceWidth

    /// MiniPlayer 与底栏视觉间距：玻璃画布高 143（抽屉区），栏体只占底部
    /// 62+12，栏上方有 69pt 透明区。VStack 间距取负值把播放框拉进
    /// 透明区，两条胶囊上下紧挨（约 10pt），与 QQ 截图一致。
    private var miniBarSpacing: CGFloat {
        let s = min(rootWidth / GlassLayout.referenceWidth, 1.15)
        return 10 - 69 * s
    }

    @ScaledMetric(relativeTo: .footnote) private var toastFontSize: CGFloat = 13

    var body: some View {
        // 背景走 .background 而不是 ZStack 子视图：CanvasBackground
        // 内部 ignoresSafeArea，作为 ZStack 子视图会把整个 ZStack
        // 撑满屏，内容跟着顶进状态栏与时间/灵动岛重叠；
        // 作 background 只扩背景本身，内容留在 safe area 内。
        Group {
            switch tab {
            case .home: HomeView(onOpenLibrary: { tab = .library })
            case .library: LibraryView()
            case .search: SearchView()
            case .queue: QueueView()
            case .stats: StatsView()
            case .settings: SettingsView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { CanvasBackground() }
        .overlay(alignment: .top) {
            // 状态栏区渐变遮罩：滚动内容在 safe area 边缘收口时
            // 与状态栏之间有一层画布色过渡，不叠影（深浅模式同色系）
            GeometryReader { geo in
                LinearGradient(
                    colors: [Theme.canvas.opacity(0.92), Theme.canvas.opacity(0)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: geo.safeAreaInsets.top + 16)
            }
            .ignoresSafeArea(.container, edges: .top)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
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
                    .font(.system(size: toastFontSize, weight: .semibold))
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(Theme.vinyl.opacity(0.88), in: Capsule())
                    .padding(.top, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { rootWidth = geo.size.width }
                    .onChange(of: geo.size.width) { _, width in
                        rootWidth = width
                    }
            }
        )
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: miniBarSpacing) {
                if player.current != nil {
                    MiniPlayer(onTap: { showNowPlaying = true },
                               onQueue: {
                                   barIndex = 1
                                   tab = .queue
                               })
                        .padding(.horizontal, 12)
                        // 抽屉展开时面板占同一区域，播放框让位淡出
                        .opacity(drawerOpen ? 0 : 1)
                        .allowsHitTesting(!drawerOpen)
                        .zIndex(1)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                LiquidGlassTabBar(
                    selection: Binding(
                        get: { barIndex },
                        set: { index in
                            barIndex = min(Self.barTabs.count - 1, max(0, index))
                            tab = Self.barTabs[barIndex]
                        }
                    ),
                    drawerOpen: $drawerOpen,
                    tabs: Self.barTabs.map { (icon: $0.icon, title: $0.title) },
                    tiles: Self.drawerTiles,
                    onTile: handleTile
                )
            }
            .animation(.spring(response: 0.45, dampingFraction: 0.85), value: player.current?.id)
            .animation(.easeInOut(duration: 0.25), value: drawerOpen)
        }
        .sheet(isPresented: $showNowPlaying) {
            NowPlayingView(onOpenQueue: {
                showNowPlaying = false
                barIndex = 1
                tab = .queue
            })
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

    // MARK: - "+" 抽屉快捷动作（全部接真实功能）

    static let drawerTiles: [(icon: String, name: String)] = [
        ("square.and.arrow.down", "导入"),
        ("qrcode.viewfinder", "扫码登录"),
        ("heart.fill", "我喜欢"),
        ("shuffle", "随机"),
        ("repeat", "循环"),
        ("playpause.fill", "播放暂停"),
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

/// 底部播放栏：借鉴 QQ 音乐的白胶囊——方形封面 + 歌名/歌手 +
/// 上一首/播放/下一首深色图标；配色换黑胶 token（浅色白胶囊、
/// 深色深胶囊），保留微形变播放键、进度细线、已换源小字。
struct MiniPlayer: View {
    @EnvironmentObject private var player: PlayerEngine
    var onTap: () -> Void
    /// 点队列钮跳队列 tab，不打断播放
    var onQueue: () -> Void = {}

    @State private var tint: Color? = nil
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ScaledMetric(relativeTo: .subheadline) private var titleSize: CGFloat = 15
    @ScaledMetric(relativeTo: .caption) private var subtitleSize: CGFloat = 12.5

    var body: some View {
        HStack(spacing: 11) {
            cover
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(player.current?.title ?? "")
                    .font(.system(size: titleSize, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(subtitleText)
                    .font(.system(size: subtitleSize))
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 0) {
                PressDeform(label: "上一首", action: { player.previous() }) {
                    Image(systemName: "backward.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 36, height: Theme.minTouch)
                }

                MorphPlayButton(
                    isPlaying: player.isPlaying,
                    isLoading: player.isLoading,
                    diameter: 40,
                    glyph: 19,
                    filled: false
                ) { player.toggle() }

                PressDeform(label: "下一首", action: { player.next() }) {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 36, height: Theme.minTouch)
                }

                PressDeform(label: "播放队列", action: onQueue) {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.ink2)
                        .frame(width: 36, height: Theme.minTouch)
                }
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 6)
        .padding(.vertical, 8)
        .background {
            // 白/深毛玻璃胶囊 + 一层极淡封面主色，不抢液态玻璃底栏
            ZStack {
                Capsule(style: .continuous)
                    .fill(.ultraThinMaterial)
                Capsule(style: .continuous)
                    .fill(Theme.panelRaised.opacity(colorScheme == .dark ? 0.72 : 0.78))
                if let tint {
                    Capsule(style: .continuous)
                        .fill(tint.opacity(0.08))
                }
            }
        }
        .overlay(
            Capsule(style: .continuous)
                .stroke(Theme.hairline.opacity(0.8), lineWidth: 1)
        )
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.10),
                radius: 16, y: 6)
        .overlay(alignment: .bottom) {
            // 底部细进度线
            GeometryReader { geo in
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: geo.size.width * progress, height: 2.5)
            }
            .frame(height: 2.5)
            .padding(.horizontal, 26)
            .offset(y: 1)
            .accessibilityHidden(true)
        }
        .contentShape(Capsule(style: .continuous))
        .onTapGesture { onTap() }
        .task(id: player.current?.artworkURL) {
            guard let url = player.current?.artworkURL else {
                tint = nil
                return
            }
            let color = await CoverColor.color(for: url)
            if player.current?.artworkURL == url {
                withAnimation(.easeInOut(duration: 0.6)) { tint = color }
            }
        }
    }

    /// 方形圆角封面；播放时右下角一小簇均衡器柱，不喧宾
    private var cover: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let url = player.current?.artworkURL {
                    CachedArtworkImage(url: url) { Theme.accentSoft }
                } else {
                    ZStack {
                        Theme.accentSoft
                        Image(systemName: "opticaldisc.fill")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(Theme.accent)
                    }
                }
            }
            .frame(width: 48, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.black.opacity(0.08), lineWidth: 1)
            )

            if player.isPlaying {
                equalizer
                    .padding(4)
            }
        }
        .frame(width: 48, height: 48)
    }

    private var equalizer: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0,
                                paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(alignment: .bottom, spacing: 1.5) {
                ForEach(0..<3, id: \.self) { i in
                    Capsule()
                        .fill(Color.white)
                        .frame(width: 2.5,
                               height: reduceMotion
                                   ? 7
                                   : 4 + 5 * abs(sin(t * 5.2 + Double(i) * 1.7)))
                }
            }
            .frame(height: 10, alignment: .bottom)
            .shadow(color: .black.opacity(0.45), radius: 2, y: 1)
        }
    }

    private var subtitleText: String {
        guard let current = player.current else { return "" }
        if let notice = player.sourceNotice {
            return "\(current.subtitle) · \(notice)"
        }
        return current.subtitle
    }

    private var progress: CGFloat {
        guard player.duration > 0 else { return 0 }
        return min(1, max(0, player.currentTime / player.duration))
    }
}
