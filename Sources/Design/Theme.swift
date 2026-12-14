import SwiftUI
import UIKit

// MARK: - Fathom Veil 组件层（Token 在 DesignTokens.swift，规范在 DESIGN.md）
// Theme 只保留旧名别名指向 FV Token，避免调用点大面积改名；新代码直接用 FV。

enum Theme {
    static let canvas = FV.groundFoot
    static let panel = FV.veil
    static let panelRaised = FV.glassButton
    static let ink = FV.text
    static let ink2 = FV.textSecondary
    static let ink3 = FV.textLabel
    static let hairline = FV.hairline
    /// 没有强调色：白色就是强调
    static let accent = FV.capsule
    static let accentSoft = FV.veilChosen
    static let onAccent = FV.onCapsule
    /// 唱片本体（图片类物件，深蓝黑）
    static let vinyl = Color(hex: 0x0E1626)
    static let vinylGroove = Color.white.opacity(0.07)

    static let pagePadding = FV.Space.cardMargin
    static let cardRadius = FV.Radius.veil
    static let rowRadius = FV.Radius.veil
    static let minTouch = FV.minTouch
}

/// 全屏地面：深海蓝渐变 + 光晕 + 暗涌（旧名保留）
struct CanvasBackground: View {
    var body: some View { FVGround() }
}

// MARK: - 根屏头部（无导航栏：35pt 标题 + 15pt 副题，24pt 边距）

struct PageHeader: View {
    let title: String
    var subtitle: String? = nil
    var trailing: AnyView? = nil

    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = FV.TypeSize.screenTitle
    @ScaledMetric(relativeTo: .subheadline) private var subtitleSize: CGFloat = FV.TypeSize.body

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(FV.font(titleSize, .medium))
                    .foregroundStyle(FV.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                if let subtitle {
                    Text(subtitle)
                        .font(FV.font(subtitleSize))
                        .foregroundStyle(FV.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            Spacer()
            if let trailing { trailing }
        }
        .padding(.horizontal, FV.Space.textMargin)
        .padding(.top, 10)
        .padding(.bottom, 14)
    }
}

/// 玻璃圆钮：42pt 圆，白 12% 填充 + 白 26% 描边，触控区 44
struct HeaderIconButton: View {
    let systemImage: String
    let label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(FV.text)
                .frame(width: FV.glassButtonSize, height: FV.glassButtonSize)
                .background(FV.glassButton, in: Circle())
                .overlay(Circle().strokeBorder(FV.buttonOutline, lineWidth: 1))
                .frame(width: FV.minTouch, height: FV.minTouch)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// 面纱卡（旧名 GlassCard）：白 10% + 渐隐 keyline，r26，无阴影无模糊
struct GlassCard<Content: View>: View {
    var padding: CGFloat = 20
    var radius: CGFloat = FV.Radius.veil
    var opacity: Double = 0.10
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .veil(radius: radius, opacity: opacity)
    }
}

/// 区块小标 = kicker（12pt Medium 字距大写，白 62%）
struct SectionTitle: View {
    let text: String
    var body: some View { FVKicker(text: text) }
}

struct EmptyStateView: View {
    let title: String
    let message: String

    @ScaledMetric(relativeTo: .headline) private var titleSize: CGFloat = FV.TypeSize.rowTitle
    @ScaledMetric(relativeTo: .subheadline) private var messageSize: CGFloat = FV.TypeSize.body

    var body: some View {
        VStack(spacing: 14) {
            VinylDisc(artworkURL: nil, size: 92, dimmed: true)
                .accessibilityHidden(true)
            Text(title)
                .font(FV.font(titleSize, .medium))
                .foregroundStyle(FV.text)
                .multilineTextAlignment(.center)
            Text(message)
                .font(FV.font(messageSize))
                .foregroundStyle(FV.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
        .padding(.horizontal, 32)
    }
}

// MARK: - 黑胶唱片（图片类物件：封面色只活在盘标里）

struct VinylDisc: View {
    var artworkURL: URL?
    var size: CGFloat
    var dimmed: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(white: 0.16), Theme.vinyl, Color(white: 0.05)],
                        center: .center,
                        startRadius: size * 0.08,
                        endRadius: size * 0.52
                    )
                )
            ForEach([0.92, 0.82, 0.72, 0.62, 0.52], id: \.self) { ratio in
                Circle()
                    .stroke(Theme.vinylGroove, lineWidth: 1)
                    .frame(width: size * ratio, height: size * ratio)
            }
            Circle()
                .trim(from: 0.05, to: 0.30)
                .stroke(Color.white.opacity(0.13), lineWidth: size * 0.05)
                .frame(width: size * 0.84, height: size * 0.84)
                .blur(radius: size * 0.03)
            // 唱片标：封面，或深蓝底 + 冰色细环
            ZStack {
                Circle().fill(FV.onCapsule)
                if let artworkURL {
                    ArtworkImage(url: artworkURL, targetSize: size * 0.36)
                }
            }
            .frame(width: size * 0.36, height: size * 0.36)
            .clipShape(Circle())
            .overlay(Circle().stroke(FV.ice.opacity(0.35), lineWidth: 1))
            // 中轴孔
            Circle()
                .fill(FV.groundMid)
                .frame(width: size * 0.045, height: size * 0.045)
                .overlay(Circle().stroke(Color.white.opacity(0.25), lineWidth: 0.5))
        }
        .frame(width: size, height: size)
        .opacity(dimmed ? 0.45 : 1)
    }
}

/// 播放时转、暂停时停在原角度的唱片
struct SpinningVinyl: View {
    var artworkURL: URL?
    var size: CGFloat
    var spinning: Bool

    @State private var baseAngle: Double = 0
    @State private var startDate: Date? = nil

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !spinning)) { context in
            VinylDisc(artworkURL: artworkURL, size: size)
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
        return baseAngle + date.timeIntervalSince(startDate) * 60
    }
}
