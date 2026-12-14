import SwiftUI
import CoreImage.CIFilterBuiltins

enum LoginProvider: String, Identifiable {
    case qq, netease, kugou
    var id: String { rawValue }
    var title: String {
        switch self {
        case .qq: return "QQ 音乐"
        case .netease: return "网易云音乐"
        case .kugou: return "酷狗音乐"
        }
    }
    var scanHint: String {
        switch self {
        case .qq: return "用手机 QQ 扫一扫"
        case .netease: return "用网易云音乐 App 扫一扫"
        case .kugou: return "用酷狗音乐 App 扫一扫"
        }
    }
}

enum QRSessionStatus {
    case waiting
    case scanned
    case expired
    case done(cookie: String, nickname: String)
    case failed(String)
}

/// 一次扫码登录会话：出码 + 轮询，由各平台服务实现
protocol QRLoginSession: AnyObject {
    func start() async throws -> UIImage
    func poll() async -> QRSessionStatus
}

final class QQQRSession: QRLoginSession {
    private var qrsig = ""
    func start() async throws -> UIImage {
        let (data, sig) = try await QQQRLogin.start()
        qrsig = sig
        guard let image = UIImage(data: data) else { throw AppError("二维码图片损坏") }
        return image
    }
    func poll() async -> QRSessionStatus {
        switch await QQQRLogin.poll(qrsig: qrsig) {
        case .waiting: return .waiting
        case .scanned: return .scanned
        case .expired: return .expired
        case .done(let cookie, let uin): return .done(cookie: cookie, nickname: uin)
        case .failed(let msg): return .failed(msg)
        }
    }
}

func makeQRImage(_ text: String) -> UIImage? {
    let filter = CIFilter.qrCodeGenerator()
    filter.message = Data(text.utf8)
    filter.correctionLevel = "M"
    guard let output = filter.outputImage else { return nil }
    let scaled = output.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
    let context = CIContext()
    guard let cg = context.createCGImage(scaled, from: scaled.extent) else { return nil }
    return UIImage(cgImage: cg)
}

struct QRLoginView: View {
    let provider: LoginProvider
    var onDone: (String, String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var image: UIImage?
    @State private var statusText = "正在生成二维码…"
    @State private var expired = false
    @State private var session: QRLoginSession?
    @State private var pollTask: Task<Void, Never>?

    @ScaledMetric(relativeTo: .title2) private var titleSize: CGFloat = 24
    @ScaledMetric(relativeTo: .subheadline) private var statusSize: CGFloat = 14

    var body: some View {
        GeometryReader { geo in
            // 二维码底板随屏宽缩放：小屏不溢出，大屏封顶 260 保证扫码距离
            let plate = min(geo.size.width - 64, 260)

            VStack(spacing: 20) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("登录\(provider.title)")
                                .font(.system(size: titleSize, weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Text(provider.scanHint)
                                .font(.footnote)
                                .foregroundStyle(Theme.ink2)
                        }
                        Spacer()
                        Button {
                            pollTask?.cancel()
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

                    GlassCard(padding: 22) {
                        VStack(spacing: 16) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(Color.white)
                                    .frame(width: plate, height: plate)
                                if let image {
                                    Image(uiImage: image)
                                        .resizable()
                                        .interpolation(.none)
                                        .frame(width: plate - 24, height: plate - 24)
                                        .accessibilityLabel("登录二维码")
                                } else {
                                    ProgressView().tint(Theme.accent)
                                }
                                if expired {
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .fill(Color.black.opacity(0.55))
                                        .frame(width: plate, height: plate)
                                    VStack(spacing: 8) {
                                        Image(systemName: "arrow.clockwise")
                                            .font(.system(size: 26, weight: .bold))
                                            .foregroundStyle(.white)
                                        Text("二维码已过期，点我刷新")
                                            .font(.footnote.weight(.bold))
                                            .foregroundStyle(.white)
                                    }
                                }
                            }
                            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .onTapGesture { if expired { restart() } }

                            Text(statusText)
                                .font(.system(size: statusSize, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                    }

                    Text("登录只存在这台手机上，用来拿你自己账号的会员音质。")
                        .font(.caption)
                        .foregroundStyle(Theme.ink2)
                        .multilineTextAlignment(.center)

                Spacer()
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            // 背景走 .background，作 ZStack 子视图会撑满屏顶进状态栏
            .background { CanvasBackground() }
        }
        .onAppear { restart() }
        .onDisappear { pollTask?.cancel() }
    }

    private func makeSession() -> QRLoginSession {
        switch provider {
        case .qq: return QQQRSession()
        case .netease: return NetEaseQRSession()
        case .kugou: return KugouQRSession()
        }
    }

    private func restart() {
        pollTask?.cancel()
        expired = false
        image = nil
        statusText = "正在生成二维码…"
        let session = makeSession()
        self.session = session
        pollTask = Task { @MainActor in
            do {
                image = try await session.start()
                statusText = "等待扫码…"
            } catch {
                statusText = error.localizedDescription
                expired = true
                return
            }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if Task.isCancelled { return }
                switch await session.poll() {
                case .waiting:
                    statusText = "等待扫码…"
                case .scanned:
                    statusText = "已扫码，在手机上点确认登录"
                case .expired:
                    statusText = "二维码已过期"
                    expired = true
                    return
                case .done(let cookie, let nickname):
                    statusText = "登录成功"
                    onDone(cookie, nickname)
                    dismiss()
                    return
                case .failed(let msg):
                    statusText = msg
                    expired = true
                    return
                }
            }
        }
    }
}
