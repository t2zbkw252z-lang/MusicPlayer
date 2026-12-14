import SwiftUI

struct SettingsView: View {
    /// 快捷动作（原「+」抽屉的 8 个动作，设置页也有一份入口）
    var onQuickAction: ((Int) -> Void)? = nil
    @EnvironmentObject private var player: PlayerEngine
    @ObservedObject private var stats = ListeningStats.shared

    @AppStorage("qq.cookie") private var qqCookie = ""
    @AppStorage("qq.quality") private var qqQuality = QQQuality.mp3_320.rawValue
    @AppStorage("jamendo.clientID") private var jamendoID = ""
    @AppStorage("netease.cookie") private var neteaseCookie = ""
    @AppStorage("netease.nickname") private var neteaseNickname = ""
    @AppStorage("kugou.cookie") private var kugouCookie = ""
    @AppStorage("kugou.nickname") private var kugouNickname = ""

    @State private var cacheText = ""
    @State private var showCookieGuide = false
    @State private var confirmResetStats = false
    @State private var loginProvider: LoginProvider?

    @ScaledMetric(relativeTo: .footnote) private var segmentFontSize: CGFloat = 13.5
    @ScaledMetric(relativeTo: .caption) private var captionFontSize: CGFloat = 12.5
    @ScaledMetric(relativeTo: .caption2) private var qualityFontSize: CGFloat = 11.5
    @ScaledMetric(relativeTo: .subheadline) private var bodyFontSize: CGFloat = 14.5
    @ScaledMetric(relativeTo: .subheadline) private var fieldFontSize: CGFloat = 14

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "设置", subtitle: "黑胶 · 你的唱机")

            ScrollView {
                VStack(spacing: FV.Space.gap) {
                    appearanceCard
                    quickActionsCard
                    accountsCard
                    jamendoCard
                    storageCard
                    aboutCard
                }
                .padding(.horizontal, Theme.pagePadding)
                .padding(.bottom, 16)
            }
        }
        .onAppear { refreshCache() }
        .sheet(item: $loginProvider) { provider in
            QRLoginView(provider: provider) { cookie, nickname in
                switch provider {
                case .qq:
                    qqCookie = cookie
                case .netease:
                    neteaseCookie = cookie
                    neteaseNickname = nickname
                case .kugou:
                    kugouCookie = cookie
                    kugouNickname = nickname
                }
            }
            .presentationCornerRadius(FV.Radius.picture)
            .presentationBackground { FVGround() }
        }
        .sheet(isPresented: $showCookieGuide) {
            CookieGuideView { showCookieGuide = false }
                .presentationCornerRadius(FV.Radius.picture)
                .presentationBackground { FVGround() }
        }
        .onChange(of: qqCookie) { _, _ in
            QQMediaLoader.shared.clearCache()
            refreshCache()
        }
        .confirmationDialog("清空听歌统计？", isPresented: $confirmResetStats, titleVisibility: .visible) {
            Button("清空", role: .destructive) { stats.reset() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("播放次数和累计时长都会归零，不能恢复。")
        }
    }

    private var appearanceCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(text: "外观")
                HStack(spacing: 14) {
                    VinylDisc(artworkURL: nil, size: 44)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("深海蓝 · Fathom Veil")
                            .font(FV.font(FV.TypeSize.navTitle, .medium))
                            .foregroundStyle(FV.text)
                        Text("一片海的颜色，固定深色")
                            .font(FV.font(FV.TypeSize.caption))
                            .foregroundStyle(FV.textSecondary)
                    }
                    Spacer()
                }
            }
        }
    }

    private var quickActionsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "快捷动作")
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: FV.Space.gap), count: 4),
                    spacing: FV.Space.gap
                ) {
                    ForEach(Array(RootView.drawerTiles.enumerated()), id: \.offset) { index, tile in
                        Button {
                            onQuickAction?(index)
                        } label: {
                            VStack(spacing: 6) {
                                Image(systemName: tile.icon)
                                    .font(.system(size: 20, weight: .medium))
                                    .frame(height: 24)
                                Text(tile.name)
                                    .font(FV.font(FV.TypeSize.tabLabel, .medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            }
                            .foregroundStyle(FV.text)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 56)
                            .veil(radius: FV.Radius.tile)
                            .contentShape(RoundedRectangle(cornerRadius: FV.Radius.tile, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(tile.name)
                    }
                }
            }
        }
    }

    private var accountsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(text: "账号")
                Text("登录你的会员账号，搜歌时自动用音质最好的那个播，不用你选。")
                    .font(FV.font(captionFontSize))
                    .foregroundStyle(FV.textSecondary)

                accountRows
                FVHairline(inset: 0)
                qualityPicker
                cookieDisclosure
            }
        }
    }

    private var accountRows: some View {
        VStack(alignment: .leading, spacing: 14) {
                accountRow(
                    provider: .qq,
                    loggedIn: AppConfig.qqLoggedIn,
                    detail: AppConfig.qqLoggedIn ? "uin \(AppConfig.qqUIN)" : "未登录",
                    logout: { qqCookie = "" }
                )
                FVHairline(inset: 0)
                accountRow(
                    provider: .netease,
                    loggedIn: AppConfig.neteaseLoggedIn,
                    detail: AppConfig.neteaseLoggedIn
                        ? (neteaseNickname.isEmpty ? "已登录" : neteaseNickname)
                        : "未登录",
                    logout: { neteaseCookie = ""; neteaseNickname = "" }
                )
                FVHairline(inset: 0)
                accountRow(
                    provider: .kugou,
                    loggedIn: AppConfig.kugouLoggedIn,
                    detail: AppConfig.kugouLoggedIn
                        ? (kugouNickname.isEmpty ? "已登录" : kugouNickname)
                        : "未登录",
                    logout: { kugouCookie = ""; kugouNickname = "" }
                )

        }
    }

    private var qualityPicker: some View {
        VStack(alignment: .leading, spacing: 14) {
                SectionTitle(text: "QQ 音质")
                HStack(spacing: 4) {
                    ForEach(QQQuality.allCases) { quality in
                        Button {
                            qqQuality = quality.rawValue
                        } label: {
                            Text(quality.title)
                                .font(FV.font(qualityFontSize, .medium))
                                .foregroundStyle(FV.text)
                                .frame(maxWidth: .infinity, minHeight: Theme.minTouch)
                                .background(qqQuality == quality.rawValue ? FV.veilChosen : Color.clear, in: Capsule())
                                .overlay(Capsule().strokeBorder(
                                    qqQuality == quality.rawValue ? Color.white : Color.clear, lineWidth: 1))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .background(FV.veil, in: Capsule())
        }
    }

    private var cookieDisclosure: some View {
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("扫码登不上时，可以手动粘贴 Cookie 兜底。")
                            .font(FV.font(FV.TypeSize.caption))
                            .foregroundStyle(FV.textSecondary)
                        cookieField(title: "QQ Cookie", text: $qqCookie)
                        cookieField(title: "网易云 Cookie（MUSIC_U）", text: $neteaseCookie)
                        cookieField(title: "酷狗 Cookie", text: $kugouCookie)
                        Button {
                            showCookieGuide = true
                        } label: {
                            Label("怎么抓 QQ Cookie", systemImage: "questionmark.circle")
                                .font(FV.font(FV.TypeSize.caption, .medium))
                                .foregroundStyle(FV.text)
                                .frame(minHeight: Theme.minTouch)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 8)
                } label: {
                    Text("手动 Cookie（兜底）")
                        .font(FV.font(segmentFontSize, .medium))
                        .foregroundStyle(FV.textSecondary)
                }
                .tint(FV.text)
    }

    private func accountRow(provider: LoginProvider, loggedIn: Bool, detail: String,
                            logout: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Image(systemName: loggedIn ? "checkmark.seal.fill" : "person.crop.circle")
                .font(.system(size: 22))
                .foregroundStyle(loggedIn ? FV.text : FV.textLabel)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(provider.title)
                    .font(FV.font(FV.TypeSize.navTitle, .medium))
                    .foregroundStyle(FV.text)
                Text(detail)
                    .font(FV.font(FV.TypeSize.caption))
                    .foregroundStyle(FV.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            Spacer()
            if loggedIn {
                Button("退出") { logout() }
                    .font(FV.font(FV.TypeSize.caption, .medium))
                    .foregroundStyle(FV.textSecondary)
                    .frame(minWidth: Theme.minTouch, minHeight: Theme.minTouch)
                    .contentShape(Rectangle())
                    .buttonStyle(.plain)
            }
            Button(loggedIn ? "重新扫码" : "扫码登录") {
                loginProvider = provider
            }
            .font(FV.font(FV.TypeSize.chip, .medium))
            .foregroundStyle(FV.text)
            .padding(.horizontal, 16)
            .frame(height: FV.chipHeight)
            .frame(minHeight: Theme.minTouch)
            .background(FV.veil, in: Capsule())
            .overlay(Capsule().strokeBorder(FV.chipOutline, lineWidth: 1))
            .contentShape(Capsule())
            .buttonStyle(.plain)
        }
    }

    private func cookieField(title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(FV.font(FV.TypeSize.caption, .medium))
                .foregroundStyle(FV.textSecondary)
            TextField("粘贴整段 Cookie", text: text, axis: .vertical)
                .lineLimit(2...6)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(FV.font(FV.TypeSize.caption))
                .foregroundStyle(FV.text)
                .tint(FV.text)
                .padding(14)
                .veil(radius: FV.Radius.tile)
        }
    }

    private var jamendoCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "Jamendo 免费曲库")
                TextField("client_id", text: $jamendoID)
                    .font(FV.font(fieldFontSize))
                    .foregroundStyle(FV.text)
                    .tint(FV.text)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .veil(radius: FV.Radius.tile)
                Text("developer.jamendo.com 注册即得，免费额度足够个人使用。Audius 和 Archive 不需要任何 key。")
                    .font(FV.font(FV.TypeSize.caption))
                    .foregroundStyle(FV.textSecondary)
                    .lineSpacing(2)
            }
        }
    }

    private var storageCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "存储与数据")
                HStack {
                    Text("解密缓存")
                        .font(FV.font(bodyFontSize, .medium))
                        .foregroundStyle(FV.text)
                    Spacer()
                    Text(cacheText)
                        .font(FV.font(FV.TypeSize.caption, .medium))
                        .monospacedDigit()
                        .foregroundStyle(FV.textSecondary)
                    Button("清空") {
                        QQMediaLoader.shared.clearCache()
                        refreshCache()
                    }
                    .font(FV.font(segmentFontSize, .medium))
                    .foregroundStyle(FV.textSecondary)
                    .frame(minWidth: Theme.minTouch, minHeight: Theme.minTouch)
                    .contentShape(Rectangle())
                    .buttonStyle(.plain)
                    .padding(.leading, 2)
                }
                FVHairline(inset: 0)
                HStack {
                    Text("听歌统计")
                        .font(FV.font(bodyFontSize, .medium))
                        .foregroundStyle(FV.text)
                    Spacer()
                    Text("\(stats.totalPlays) 次播放")
                        .font(FV.font(FV.TypeSize.caption, .medium))
                        .monospacedDigit()
                        .foregroundStyle(FV.textSecondary)
                    Button("清空") {
                        confirmResetStats = true
                    }
                    .font(FV.font(segmentFontSize, .medium))
                    .foregroundStyle(FV.textSecondary)
                    .frame(minWidth: Theme.minTouch, minHeight: Theme.minTouch)
                    .contentShape(Rectangle())
                    .buttonStyle(.plain)
                    .padding(.leading, 2)
                }
            }
        }
    }

    private var aboutCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "关于")
                HStack(spacing: 14) {
                    VinylDisc(artworkURL: nil, size: 52)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("黑胶")
                            .font(FV.font(FV.TypeSize.navTitle, .medium))
                            .foregroundStyle(FV.text)
                        Text("全部曲库一起搜，自动挑最好的音质")
                            .font(FV.font(captionFontSize))
                            .foregroundStyle(FV.textSecondary)
                    }
                    Spacer()
                }
                FVHairline(inset: 0)
                HStack {
                    Text("版本")
                        .font(FV.font(bodyFontSize, .medium))
                        .foregroundStyle(FV.text)
                    Spacer()
                    Text(appVersion)
                        .font(FV.font(FV.TypeSize.caption, .medium))
                        .monospacedDigit()
                        .foregroundStyle(FV.textSecondary)
                }
                HStack {
                    Text("guid")
                        .font(FV.font(bodyFontSize, .medium))
                        .foregroundStyle(FV.text)
                    Spacer()
                    Text(AppConfig.qqGUID)
                        .font(FV.font(qualityFontSize, .medium))
                        .foregroundStyle(FV.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
        }
    }

    /// 版本号以工程配置为准（project.yml），不在界面里写死
    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    private func refreshCache() {
        let bytes = QQMediaLoader.shared.cachedSize()
        let mb = Double(bytes) / 1024 / 1024
        cacheText = String(format: "%.1f MB", mb)
    }
}

struct CookieGuideView: View {
    @Environment(\.dismiss) private var dismiss
    var onClose: () -> Void

    @ScaledMetric(relativeTo: .subheadline) private var stepFontSize: CGFloat = 14
    @ScaledMetric(relativeTo: .caption) private var monoFontSize: CGFloat = 12.5

    var body: some View {
        ZStack {
            CanvasBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("抓 QQ 音乐 Cookie")
                            .font(FV.font(FV.TypeSize.section, .medium))
                            .foregroundStyle(FV.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer()
                        Button {
                            onClose()
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(FV.text)
                                .frame(width: FV.glassButtonSize, height: FV.glassButtonSize)
                                .background(FV.glassButton, in: Circle())
                                .overlay(Circle().strokeBorder(FV.buttonOutline, lineWidth: 1))
                                // 视觉 34，触控区补到 HIG 下限 44
                                .frame(width: Theme.minTouch, height: Theme.minTouch)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("关闭")
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 13) {
                            step(1, "电脑浏览器打开 y.qq.com，登录你的会员账号")
                            step(2, "F12 → Network → 刷新页面 → 点任意 musicu.fcg 请求")
                            step(3, "复制 Request Headers 里的整条 Cookie")
                            step(4, "回来粘进设置，回车保存")
                            step(5, "手机抓包方式相同：用 Stream / Charles 抓 QQ 音乐 App 的 musicu.fcg")
                        }
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(text: "必需的字段")
                            Text("uin=o0123456789（或纯数字）\nqm_keyst=Q_H_L_...\nqqmusic_key=Q_H_L_...")
                                .font(FV.font(monoFontSize, .medium))
                                .foregroundStyle(FV.text)
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .veil(radius: FV.Radius.tile)
                            Text("要点：qm_keyst 决定会员权限；uin 必须是同一账号。缺 uin 时接口会按匿名处理，只能拿 128k 试听。")
                                .font(FV.font(monoFontSize))
                                .foregroundStyle(FV.textSecondary)
                                .lineSpacing(2)
                        }
                    }
                }
                .padding(FV.Space.textMargin)
            }
        }
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Text("\(number)")
                .font(FV.font(12, .medium))
                .foregroundStyle(FV.onCapsule)
                .frame(width: 22, height: 22)
                .background(FV.capsule, in: Circle())
            Text(text)
                .font(FV.font(stepFontSize))
                .foregroundStyle(FV.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}
