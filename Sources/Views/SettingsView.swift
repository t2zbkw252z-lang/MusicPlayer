import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var player: PlayerEngine

    @AppStorage("qq.cookie") private var qqCookie = ""
    @AppStorage("qq.quality") private var qqQuality = QQQuality.mp3_320.rawValue
    @AppStorage("jamendo.clientID") private var jamendoID = ""

    @State private var cacheText = ""
    @State private var showCookieGuide = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("粘贴整段 Cookie", text: $qqCookie, axis: .vertical)
                        .lineLimit(3...8)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(size: 12, design: .monospaced))

                    Picker("音质", selection: $qqQuality) {
                        ForEach(QQQuality.allCases) { q in
                            Text(q.title).tag(q.rawValue)
                        }
                    }

                    HStack {
                        Text("当前身份")
                        Spacer()
                        Text(AppConfig.qqLoggedIn ? "uin \(AppConfig.qqUIN)" : "未登录")
                            .foregroundStyle(AppConfig.qqLoggedIn ? .green : .secondary)
                            .font(.system(size: 13, design: .monospaced))
                    }

                    Button("怎么抓 Cookie") { showCookieGuide = true }
                } header: {
                    Text("QQ 音乐会员")
                } footer: {
                    Text("Cookie 只存在本机 UserDefaults。FLAC / Hi-Res 拿到的是 QMC2 加密文件，App 会下载后本地解密再播；320k 以下直接走流。")
                }

                Section {
                    TextField("client_id", text: $jamendoID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Jamendo 免费曲库")
                } footer: {
                    Text("developer.jamendo.com 注册即得，免费额度足够个人使用。Audius 和 Archive 不需要任何 key。")
                }

                Section {
                    HStack {
                        Text("解密缓存")
                        Spacer()
                        Text(cacheText).foregroundStyle(.secondary)
                    }
                    Button("清空缓存", role: .destructive) {
                        QQMediaLoader.shared.clearCache()
                        refreshCache()
                    }
                } header: {
                    Text("存储")
                }

                Section("关于") {
                    HStack {
                        Text("版本")
                        Spacer()
                        Text("1.0.0").foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("guid")
                        Spacer()
                        Text(AppConfig.qqGUID)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("设置")
            .onAppear { refreshCache() }
            .sheet(isPresented: $showCookieGuide) {
                CookieGuideView { showCookieGuide = false }
            }
            .onChange(of: qqCookie) { _ in
                // 换 cookie 后旧缓存作废
                QQMediaLoader.shared.clearCache()
                refreshCache()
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
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("1. 电脑浏览器打开 y.qq.com，登录你的会员账号")
                    Text("2. F12 → Network → 刷新页面 → 点任意 musicu.fcg 请求")
                    Text("3. 复制 Request Headers 里的整条 Cookie")
                    Text("4. 回来粘进设置，回车保存")
                    Text("5. 手机抓包方式相同：用 Stream / Charles 抓 QQ 音乐 App 的 musicu.fcg")
                        .fixedSize(horizontal: false, vertical: true)

                    Divider()

                    Text("必需的字段")
                        .font(.headline)
                    Text("uin=o0123456789（或纯数字）\nqm_keyst=Q_H_L_...\nqqmusic_key=Q_H_L_...")
                        .font(.system(size: 12, design: .monospaced))
                        .padding(10)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))

                    Text("要点：qm_keyst 决定会员权限；uin 必须是同一账号。缺 uin 时接口会按匿名处理，只能拿 128k 试听。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(18)
            }
            .navigationTitle("抓 QQ 音乐 Cookie")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("好") {
                        onClose()
                        dismiss()
                    }
                }
            }
        }
    }
}
