import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var player: PlayerEngine
    @ObservedObject private var stats = ListeningStats.shared

    @AppStorage("qq.cookie") private var qqCookie = ""
    @AppStorage("qq.quality") private var qqQuality = QQQuality.mp3_320.rawValue
    @AppStorage("jamendo.clientID") private var jamendoID = ""
    @AppStorage("appearance") private var appearance = "system"

    @State private var cacheText = ""
    @State private var showCookieGuide = false
    @State private var confirmResetStats = false

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "设置", subtitle: "黑胶 · 你的唱机")

            ScrollView {
                VStack(spacing: 14) {
                    appearanceCard
                    qqCard
                    jamendoCard
                    storageCard
                    aboutCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
        }
        .onAppear { refreshCache() }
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
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundStyle(appearance == value ? Theme.onAccent : Theme.ink2)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(appearance == value ? Theme.accent : Color.clear, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .background(Theme.canvas, in: Capsule())
            }
        }
    }

    private var qqCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionTitle(text: "QQ 音乐会员")
                    Spacer()
                    Text(AppConfig.qqLoggedIn ? "uin \(AppConfig.qqUIN)" : "未登录")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AppConfig.qqLoggedIn ? Theme.accent : Theme.ink3)
                }

                TextField("粘贴整段 Cookie", text: $qqCookie, axis: .vertical)
                    .lineLimit(3...8)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.ink)
                    .padding(12)
                    .background(Theme.panelRaised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Theme.hairline, lineWidth: 1)
                    )

                HStack(spacing: 4) {
                    ForEach(QQQuality.allCases) { quality in
                        Button {
                            qqQuality = quality.rawValue
                        } label: {
                            Text(quality.title)
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(qqQuality == quality.rawValue ? Theme.onAccent : Theme.ink2)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(qqQuality == quality.rawValue ? Theme.accent : Color.clear, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .background(Theme.canvas, in: Capsule())

                Button {
                    showCookieGuide = true
                } label: {
                    Label("怎么抓 Cookie", systemImage: "questionmark.circle")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)

                Text("Cookie 只存在本机。FLAC / Hi-Res 拿到的是 QMC2 加密文件，App 会下载后本地解密再播；320k 以下直接走流。")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.ink2)
                    .lineSpacing(2)
            }
        }
    }

    private var jamendoCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "Jamendo 免费曲库")
                TextField("client_id", text: $jamendoID)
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
                Text("developer.jamendo.com 注册即得，免费额度足够个人使用。Audius 和 Archive 不需要任何 key。")
                    .font(.system(size: 12))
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
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text(cacheText)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(Theme.ink2)
                    Button("清空") {
                        QQMediaLoader.shared.clearCache()
                        refreshCache()
                    }
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(Theme.accent)
                    .buttonStyle(.plain)
                    .padding(.leading, 10)
                }
                Divider().overlay(Theme.hairline)
                HStack {
                    Text("听歌统计")
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(stats.totalPlays) 次播放")
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(Theme.ink2)
                    Button("清空") {
                        confirmResetStats = true
                    }
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(Theme.accent)
                    .buttonStyle(.plain)
                    .padding(.leading, 10)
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
                    VStack(alignment: .leading, spacing: 3) {
                        Text("黑胶")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.ink)
                        Text("本地 · 免费源 · QQ 音乐，一个唱机全搞定")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.ink2)
                    }
                    Spacer()
                }
                Divider().overlay(Theme.hairline)
                HStack {
                    Text("版本")
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text("2.0.0")
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(Theme.ink2)
                }
                HStack {
                    Text("guid")
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text(AppConfig.qqGUID)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(Theme.ink2)
                        .lineLimit(1)
                }
            }
        }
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

    var body: some View {
        ZStack {
            CanvasBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("抓 QQ 音乐 Cookie")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.ink)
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
                        }
                        .buttonStyle(.plain)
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
                                .font(.system(size: 12.5, design: .monospaced))
                                .foregroundStyle(Theme.ink)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Theme.canvas, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            Text("要点：qm_keyst 决定会员权限；uin 必须是同一账号。缺 uin 时接口会按匿名处理，只能拿 128k 试听。")
                                .font(.system(size: 12.5))
                                .foregroundStyle(Theme.ink2)
                                .lineSpacing(2)
                        }
                    }
                }
                .padding(20)
            }
        }
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Text("\(number)")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.onAccent)
                .frame(width: 22, height: 22)
                .background(Theme.accent, in: Circle())
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}
