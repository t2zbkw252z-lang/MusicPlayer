import SwiftUI
import UIKit

// MARK: - 「黑胶」设计语言：雾灰桌面 + 黑色唱片 + 一抹树莓红

extension UIColor {
    convenience init(rgb: UInt) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension Color {
    init(light: UInt, dark: UInt) {
        self.init(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(rgb: dark) : UIColor(rgb: light)
        })
    }
}

enum Theme {
    /// 雾灰桌面画布
    static let canvas = Color(light: 0xECE9E4, dark: 0x111113)
    /// 画布上的浮起面板
    static let panel = Color(light: 0xF7F5F1, dark: 0x1C1C1F)
    static let panelRaised = Color(light: 0xFFFFFF, dark: 0x26262B)
    static let ink = Color(light: 0x17171A, dark: 0xF4F2EE)
    static let ink2 = Color(light: 0x6E6A63, dark: 0xA09C94)
    static let ink3 = Color(light: 0xB4AFA6, dark: 0x5C5952)
    static let hairline = Color(light: 0xDDD8CF, dark: 0x2E2E33)
    /// 唯一强调色：树莓红
    static let accent = Color(light: 0xC21847, dark: 0xE93D6E)
    static let accentSoft = Color(light: 0xF6DCE4, dark: 0x3A1622)
    static let onAccent = Color.white
    /// 唱片本体
    static let vinyl = Color(light: 0x17171A, dark: 0x0A0A0C)
    static let vinylGroove = Color.white.opacity(0.07)

    // MARK: 布局 token（全 App 共用，适配只改这里）
    /// 页面左右边距
    static let pagePadding: CGFloat = 16
    /// 玻璃卡片圆角
    static let cardRadius: CGFloat = 22
    /// 歌曲行圆角
    static let rowRadius: CGFloat = 20
    /// HIG 最小触控目标
    static let minTouch: CGFloat = 44
}

// MARK: - 通用组件

struct CanvasBackground: View {
    var body: some View {
        ZStack {
            Theme.canvas
            // 顶部一抹柔光，像桌面上的光
            RadialGradient(
                colors: [Theme.accent.opacity(0.10), .clear],
                center: UnitPoint(x: 0.85, y: -0.05),
                startRadius: 0,
                endRadius: 420
            )
            RadialGradient(
                colors: [Color.white.opacity(0.35), .clear],
                center: UnitPoint(x: 0.1, y: 0),
                startRadius: 0,
                endRadius: 380
            )
        }
        .ignoresSafeArea()
    }
}

struct PageHeader: View {
    let title: String
    var subtitle: String? = nil
    var trailing: AnyView? = nil

    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 32
    @ScaledMetric(relativeTo: .footnote) private var subtitleSize: CGFloat = 13

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: titleSize, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: subtitleSize))
                        .foregroundStyle(Theme.ink2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            Spacer()
            if let trailing { trailing }
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .padding(.bottom, 12)
    }
}

struct HeaderIconButton: View {
    let systemImage: String
    let label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 40, height: 40)
                .background(Theme.panelRaised, in: Circle())
                .overlay(Circle().stroke(Theme.hairline, lineWidth: 1))
                .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
                // 视觉 40，触控区补到 HIG 下限 44
                .frame(width: Theme.minTouch, height: Theme.minTouch)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel,
                        in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.05), radius: 14, y: 6)
    }
}

struct SectionTitle: View {
    let text: String

    @ScaledMetric(relativeTo: .footnote) private var fontSize: CGFloat = 13

    var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: .semibold))
            .foregroundStyle(Theme.ink2)
            .textCase(.uppercase)
            .kerning(0.6)
    }
}

struct EmptyStateView: View {
    let title: String
    let message: String
    /// 紧凑版：唱片缩小、上下留白收紧（搜索页键盘弹起等矮视口）
    var compact: Bool = false

    @ScaledMetric(relativeTo: .headline) private var titleSize: CGFloat = 17
    @ScaledMetric(relativeTo: .footnote) private var messageSize: CGFloat = 13

    var body: some View {
        VStack(spacing: 14) {
            VinylDisc(artworkURL: nil, size: compact ? 64 : 92, dimmed: true)
                .accessibilityHidden(true)
            Text(title)
                .font(.system(size: titleSize, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.system(size: messageSize))
                .foregroundStyle(Theme.ink2)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, compact ? 18 : 44)
        .padding(.horizontal, 32)
    }
}

// MARK: - 黑胶唱片

struct VinylDisc: View {
    var artworkURL: URL?
    var size: CGFloat
    var dimmed: Bool = false
    /// 中轴孔颜色：默认跟画布走；澄澈背景的播放页传浅色
    var holeColor: Color = Theme.canvas

    var body: some View {
        ZStack {
            // 盘身
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(white: 0.16), Theme.vinyl, Color(white: 0.05)],
                        center: .center,
                        startRadius: size * 0.08,
                        endRadius: size * 0.52
                    )
                )
            // 沟槽
            ForEach([0.92, 0.82, 0.72, 0.62, 0.52], id: \.self) { ratio in
                Circle()
                    .stroke(Theme.vinylGroove, lineWidth: 1)
                    .frame(width: size * ratio, height: size * ratio)
            }
            // 高光弧
            Circle()
                .trim(from: 0.05, to: 0.30)
                .stroke(Color.white.opacity(0.13), lineWidth: size * 0.05)
                .frame(width: size * 0.84, height: size * 0.84)
                .blur(radius: size * 0.03)
            // 唱片标：封面或树莓红
            ZStack {
                Circle().fill(Theme.accent)
                if let artworkURL {
                    CachedArtworkImage(url: artworkURL) { Color.clear }
                }
            }
            .frame(width: size * 0.36, height: size * 0.36)
            .clipShape(Circle())
            .overlay(Circle().stroke(Color.black.opacity(0.25), lineWidth: 1))
            // 中轴孔
            Circle()
                .fill(holeColor)
                .frame(width: size * 0.045, height: size * 0.045)
                .overlay(Circle().stroke(Color.black.opacity(0.3), lineWidth: 0.5))
        }
        .frame(width: size, height: size)
        .opacity(dimmed ? 0.45 : 1)
        .shadow(color: .black.opacity(0.28), radius: size * 0.06, y: size * 0.035)
    }
}

/// 播放时转、暂停时停在原角度的唱片
struct SpinningVinyl: View {
    var artworkURL: URL?
    var size: CGFloat
    var spinning: Bool
    var holeColor: Color = Theme.canvas

    @State private var baseAngle: Double = 0
    @State private var startDate: Date? = nil

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !spinning)) { context in
            VinylDisc(artworkURL: artworkURL, size: size, holeColor: holeColor)
                .rotationEffect(.degrees(angle(at: context.date)))
        }
        .frame(width: size, height: size)
        .onAppear {
            if spinning { startDate = Date() }
        }
        .onChange(of: spinning) { _, nowSpinning in
            if nowSpinning {
                startDate = Date()
            } else {
                baseAngle = angle(at: Date())
                startDate = nil
            }
        }
    }

    private func angle(at date: Date) -> Double {
        guard spinning, let startDate else { return baseAngle }
        // 约 10 rpm，沉稳的转速
        return baseAngle + date.timeIntervalSince(startDate) * 60
    }
}
