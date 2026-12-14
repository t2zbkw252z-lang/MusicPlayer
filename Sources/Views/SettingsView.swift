import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var player: PlayerEngine
    @ObservedObject private var stats = ListeningStats.shared

    @AppStorage("qq.cookie") private var qqCookie = ""
    @AppStorage("qq.quality") private var qqQuality = QQQuality.mp3_320.rawValue
    @AppStorage("jamendo.clientID") private var jamendoID = ""
    @AppStorage("netease.cookie") private var neteaseCookie = ""
    @AppStorage("netease.nickname") private var neteaseNickname = ""
    @AppStorage("kugou.cookie") private var kugouCookie = ""
    @AppStorage("kugou.nickname") private var kugouNickname = ""
    @AppStorage("appearance") private var appearance = "system"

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
                VStack(spacing: 14) {
                    appearanceCard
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
        }
        .sheet(isPresented: $showCookieGuide) {
            CookieGuideView { showCookieGuide = false }
        }
        .onChange(of: qqCookie) { _ in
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
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "外观")
                HStack(spacing: 4) {
                    ForEach([("system", "跟随系统"), ("light", "浅色"), ("dark", "深色")], id: \.0) { value, title in
                        Button {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                                appearance = value
                            }
                        } label: {
                            Text(title)
                                .font(.system(size: segmentFontSize, weight: .bold))
                                .foregroundStyle(appearance == value ? Theme.onAccent : Theme.ink2)
                                .frame(maxWidth: .infinity, minHeight: Theme.minTouch)
                                .background(appearance == value ? Theme.accent : Color.clear, in: Capsule())
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .background(Theme.canvas, in: Capsule())
            }
        }
    }

    private var accountsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(text: "账号")
                Text("登录你的会员账号，搜歌时自动用音质最好的那个播，不用你选。")
                    .font(.system(size: captionFontSize))
                    .foregroundStyle(Theme.ink2)

                accountRow(
                    provider: .qq,
                    loggedIn: AppConfig.qqLoggedIn,
                    detail: AppConfig.qqLoggedIn ? "uin \(AppConfig.qqUIN)" : "未登录",
                    logout: { qqCookie = "" }
                )
                Divider().overlay(Theme.hairline)
                accountRow(
                    provider: .netease,
                    loggedIn: AppConfig.neteaseLoggedIn,
                    detail: AppConfig.neteaseLoggedIn
                        ? (neteaseNickname.isEmpty ? "已登录" : neteaseNickname)
                        : "未登录",
                    logout: { neteaseCookie = ""; neteaseNickname = "" }
                )
                Divider().overlay(Theme.hairline)
                accountRow(
                    provider: .kugou,
                    loggedIn: AppConfig.kugouLoggedIn,
                    detail: AppConfig.kugouLoggedIn
                        ? (kugouNickname.isEmpty ? "已登录" : kugouNickname)
                        : "未登录",
                    logout: { kugouCookie = ""; kugouNickname = "" }
                )

                Divider().overlay(Theme.hairline)
                SectionTitle(text: "QQ 音质")
                HStack(spacing: 4) {
                    ForEach(QQQuality.allCases) { quality in
                        Button {
                            qqQuality = quality.rawValue
                        } label: {
                            Text(quality.title)
                                .font(.system(size: qualityFontSize, weight: .bold))
                                .foregroundStyle(qqQuality == quality.rawValue ? Theme.onAccent : Theme.ink2)
                                .frame(maxWidth: .infinity, minHeight: Theme.minTouch)
                                .background(qqQuality == quality.rawValue ? Theme.accent : Color.clear, in: Capsule())
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .background(Theme.canvas, in: Capsule())

                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("扫码登不上时，可以手动粘贴 Cookie 兜底。")
                            .font(.caption)
                            .foregroundStyle(Theme.ink2)
                        cookieField(title: "QQ Cookie", text: $qqCookie)
                        cookieField(title: "网易云 Cookie（MUSIC_U）", text: $neteaseCookie)
                        cookieField(title: "酷狗 Cookie", text: $kugouCookie)
                        Button {
                            showCookieGuide = true
                        } label: {
                            Label("怎么抓 QQ Cookie", systemImage: "questionmark.circle")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                                .frame(minHeight: Theme.minTouch)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 8)
                } label: {
                    Text("手动 Cookie（兜底）")
                        .font(.system(size: segmentFontSize, weight: .semibold))
                        .foregroundStyle(Theme.ink2)
                }
                .tint(Theme.accent)
            }
        }
    }

    private func accountRow(provider: LoginProvider, loggedIn: Bool, detail: String,
                            logout: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Image(systemName: loggedIn ? "checkmark.seal.fill" : "person.crop.circle")
                .font(.system(size: 22))
                .foregroundStyle(loggedIn ? Theme.accent : Theme.ink3)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(provider.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.ink)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            Spacer()
            if loggedIn {
                Button("退出") { logout() }
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Theme.ink2)
                    .frame(minWidth: Theme.minTouch, minHeight: Theme.minTouch)
                    .contentShape(Rectangle())
                    .buttonStyle(.plain)
            }
            Button(loggedIn ? "重新扫码" : "扫码登录") {
                loginProvider = provider
            }
            .font(.system(size: segmentFontSize, weight: .bold))
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, 14)
            .frame(minHeight: Theme.minTouch)
            .background(Theme.accent, in: Capsule())
            .contentShape(Capsule())
            .buttonStyle(.plain)
        }
    }

    private func cookieField(title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.ink2)
            TextField("粘贴整段 Cookie", text: text, axis: .vertical)
                .lineLimit(2...6)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(Theme.ink)
                .padding(12)
                .background(Theme.panelRaised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Theme.hairline, lineWidth: 1)
                )
        }
    }

    private var jamendoCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "Jamendo 免费曲库")
                TextField("client_id", text: $jamendoID)
                    .font(.system(size: fieldFontSize))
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
                Text("developer.jamendo.com 注册即得，免费额度足够个人使用。Audius 和 Archive 不需要任何 key。")
                    .font(.caption)
                    .foregroundStyle(Theme.ink2)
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
                        .font(.system(size: bodyFontSize, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text(cacheText)
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundStyle(Theme.ink2)
                    Button("清空") {
                        QQMediaLoader.shared.clearCache()
                        refreshCache()
                    }
                    .font(.system(size: segmentFontSize, weight: .bold))
                    .foregroundStyle(Theme.accent)
                    .frame(minWidth: Theme.minTouch, minHeight: Theme.minTouch)
                    .contentShape(Rectangle())
                    .buttonStyle(.plain)
                    .padding(.leading, 2)
                }
                Divider().overlay(Theme.hairline)
                HStack {
                    Text("听歌统计")
                        .font(.system(size: bodyFontSize, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(stats.totalPlays) 次播放")
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundStyle(Theme.ink2)
                    Button("清空") {
                        confirmResetStats = true
                    }
                    .font(.system(size: segmentFontSize, weight: .bold))
                    .foregroundStyle(Theme.accent)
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
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundStyle(Theme.ink)
                        Text("全部曲库一起搜，自动挑最好的音质")
                            .font(.system(size: captionFontSize))
                            .foregroundStyle(Theme.ink2)
                    }
                    Spacer()
                }
                Divider().overlay(Theme.hairline)
                HStack {
                    Text("版本")
                        .font(.system(size: bodyFontSize, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text(appVersion)
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundStyle(Theme.ink2)
                }
                HStack {
                    Text("guid")
                        .font(.system(size: bodyFontSize, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text(AppConfig.qqGUID)
                        .font(.system(size: qualityFontSize, design: .monospaced))
                        .foregroundStyle(Theme.ink2)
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
        ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("抓 QQ 音乐 Cookie")
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer()
                        Button {
                            onClose()
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Theme.ink)
                                .frame(width: 34, height: 34)
                                .background(Theme.panelRaised, in: Circle())
                                .overlay(Circle().stroke(Theme.hairline, lineWidth: 1))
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
                                .font(.system(size: monoFontSize, design: .monospaced))
                                .foregroundStyle(Theme.ink)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Theme.canvas, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            Text("要点：qm_keyst 决定会员权限；uin 必须是同一账号。缺 uin 时接口会按匿名处理，只能拿 128k 试听。")
                                .font(.system(size: monoFontSize))
                                .foregroundStyle(Theme.ink2)
                                .lineSpacing(2)
                        }
                    }
                }
            .padding(20)
        }
        // 背景走 .background，作 ZStack 子视图会撑满屏顶进状态栏
        .background { CanvasBackground() }
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Text("\(number)")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.onAccent)
                .frame(width: 22, height: 22)
                .background(Theme.accent, in: Circle())
            Text(text)
                .font(.system(size: stepFontSize))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}
