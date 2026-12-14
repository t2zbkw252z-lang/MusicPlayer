import SwiftUI
import UIKit

// MARK: - Fathom Veil 设计 Token（唯一来源，见仓库根目录 DESIGN.md）
// 一片深海蓝渐变地面 + 白色半透明「海玻璃」面纱 + 白色圆体字。
// 没有强调色：白色就是强调；每屏至多一颗不透明白胶囊。
// 所有界面颜色 / 字号 / 间距 / 圆角 / 动效都从这里取，视图里不许再写死。

extension Color {
    /// 0xRRGGBB 十六进制色（DESIGN.md 色板原样）
    init(hex: UInt) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

enum FV {
    // MARK: 地面（永远深海蓝，App 固定深色外观）
    static let groundTop = Color(hex: 0x175E91)
    static let groundMid = Color(hex: 0x1B5290)
    static let groundFoot = Color(hex: 0x234685)
    /// 左上光晕（42% → 透明）
    static let bloom = Color(hex: 0x3C8FC4)
    /// 右下暗涌（55% → 透明）
    static let undertow = Color(hex: 0x1C3379)
    /// 底栏填充（94% 不透明）
    static let tabBar = Color(hex: 0x20427F).opacity(0.94)

    // MARK: 面纱与线（全是白色，靠不透明度分层）
    /// 卡片 / 行 / 瓦片 / 输入框 / 空闲 chip
    static let veil = Color.white.opacity(0.10)
    /// 当前项（正在播放 / 今天 / 下一个），每列至多一个
    static let veilCurrent = Color.white.opacity(0.17)
    /// 玻璃圆钮
    static let glassButton = Color.white.opacity(0.12)
    /// 选中 chip（表单内、非主胶囊时）：白 22% + 纯白描边
    static let veilChosen = Color.white.opacity(0.22)
    /// 面纱描边：上沿白 30% → 下沿白 7% 的 1pt 渐变 keyline
    static let keylineTop = Color.white.opacity(0.30)
    static let keylineFoot = Color.white.opacity(0.07)
    static let chipOutline = Color.white.opacity(0.28)
    static let buttonOutline = Color.white.opacity(0.26)
    static let pictureOutline = Color.white.opacity(0.17)
    static let hairline = Color.white.opacity(0.12)
    static let chartBaseline = Color.white.opacity(0.20)

    // MARK: 文字（白色阶梯，永不用灰）
    static let text = Color.white
    static let textSecondary = Color.white.opacity(0.76)
    /// kicker / 轴标签 / 已完成项
    static let textLabel = Color.white.opacity(0.62)
    static let tabIdle = Color.white.opacity(0.58)
    static let chipIdleText = Color.white.opacity(0.90)
    /// 白胶囊上的深蓝字（系统里唯一的深色字）
    static let onCapsule = Color(hex: 0x12305F)

    // MARK: 强调（白色本身）
    static let capsule = Color.white
    /// 月桂枝 / 精细装饰专用，永不做文字或填充
    static let ice = Color(hex: 0xD7F0FF)
    /// 图片上压字时的下半渐暗罩
    static let pictureScrim = Color(hex: 0x0B1F4C)

    // MARK: 图表（透明白 + 一处纯白高亮）
    static let chartBar = Color.white.opacity(0.30)
    static let chartLine = Color.white.opacity(0.46)
    static let chartAreaTop = Color.white.opacity(0.16)
    static let progressTrack = Color.white.opacity(0.16)

    // MARK: 圆角（全部连续曲率，没有方角）
    enum Radius {
        static let thumb: CGFloat = 18      // 行内 70pt 缩略图
        static let thumbSmall: CGFloat = 14 // 48pt 小缩略图的等比缩放
        static let tile: CGFloat = 22       // 小瓦片 / 字段
        static let summary: CGFloat = 24    // 紧凑摘要卡
        static let veil: CGFloat = 26       // 宽卡 / 列表行 / 播放器卡
        static let picture: CGFloat = 28    // 封面图 / sheet 顶角 / 海报
    }

    // MARK: 间距
    enum Space {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let gap: CGFloat = 10        // 面纱之间
        static let md: CGFloat = 14
        static let cardMargin: CGFloat = 16 // 面纱距屏边
        static let lg: CGFloat = 20
        static let textMargin: CGFloat = 24 // 标题 / chip / 主胶囊距屏边
    }

    // MARK: 字阶（SF Rounded，Regular / Medium 两种字重；中文自动落 PingFang SC）
    enum TypeSize {
        static let heroFigure: CGFloat = 76
        static let figure: CGFloat = 38
        static let screenTitle: CGFloat = 35
        static let heroTitle: CGFloat = 32
        static let tileFigure: CGFloat = 27
        static let section: CGFloat = 23
        static let rowTitle: CGFloat = 19
        static let button: CGFloat = 18
        static let navTitle: CGFloat = 17
        static let body: CGFloat = 15
        static let chip: CGFloat = 15
        static let caption: CGFloat = 14
        static let kicker: CGFloat = 12
        static let tabLabel: CGFloat = 11
    }

    /// kicker 字距（中文行降到 0.5）
    static let kickerTracking: CGFloat = 1.1
    static let kickerTrackingCJK: CGFloat = 0.5

    /// 统一字体入口：圆体、只许 Regular / Medium。
    /// 动态字体由各视图的 @ScaledMetric 给出缩放后字号，再传进来。
    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    // MARK: 动效（慢而潮汐：300–450ms ease-in-out，不弹跳不过冲）
    enum Motion {
        static let standard = Animation.easeInOut(duration: 0.38)
        static let quick = Animation.easeInOut(duration: 0.30)
        static let chip = Animation.easeInOut(duration: 0.25)
        static let enter = Animation.easeInOut(duration: 0.45)
        static let crossfade = Animation.easeInOut(duration: 0.45)
    }

    // MARK: 尺寸常量
    static let minTouch: CGFloat = 44
    static let chipHeight: CGFloat = 36
    static let glassButtonSize: CGFloat = 42
    static let primaryCapsuleHeight: CGFloat = 56
}

// MARK: - 地面（一整片海：三段蓝渐变 + 左上光晕 + 右下暗涌）

struct FVGround: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [FV.groundTop, FV.groundMid, FV.groundFoot],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [FV.bloom.opacity(0.42), .clear],
                center: UnitPoint(x: 0.12, y: 0.0),
                startRadius: 0,
                endRadius: 430
            )
            RadialGradient(
                colors: [FV.undertow.opacity(0.55), .clear],
                center: UnitPoint(x: 0.92, y: 1.04),
                startRadius: 0,
                endRadius: 470
            )
        }
        .ignoresSafeArea()
    }
}

// MARK: - 面纱（白 10% 填充 + 渐隐 keyline，无阴影无模糊）

extension View {
    func veil(radius: CGFloat = FV.Radius.veil, opacity: Double = 0.10) -> some View {
        background(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Color.white.opacity(opacity))
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [FV.keylineTop, FV.keylineFoot],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                )
        )
    }

    /// 图片描边（封面 / 海报，r28 或 r18）
    func pictureOutline(radius: CGFloat) -> some View {
        overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(FV.pictureOutline, lineWidth: 1)
        )
    }
}

// MARK: - Kicker（12pt Medium 大写字距标签，垫在标题 / 数字上方）

struct FVKicker: View {
    let text: String
    var color: Color = FV.textLabel

    var body: some View {
        Text(text.uppercased())
            .font(FV.font(FV.TypeSize.kicker, .medium))
            .tracking(FV.kickerTrackingCJK)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
    }
}

// MARK: - 分隔细线（面纱内部，左右各缩进 20）

struct FVHairline: View {
    var inset: CGFloat = 20
    var body: some View {
        Rectangle()
            .fill(FV.hairline)
            .frame(height: 1)
            .padding(.horizontal, inset)
    }
}

// MARK: - 月桂枝（统计页 hero 数字两侧的庆典装饰，淡冰色）

struct LaurelSpray: View {
    var mirrored: Bool = false

    var body: some View {
        Canvas { ctx, size in
            // 茎：一道圆弧（半径 = 高的一半），左枝是 "(" 形
            let r = size.height / 2
            let center = CGPoint(x: size.width + r * 0.55, y: size.height / 2)
            let start = Angle.degrees(180 + 57)
            let end = Angle.degrees(180 - 57)
            var stem = Path()
            stem.addArc(center: center, radius: r,
                        startAngle: start, endAngle: end, clockwise: true)
            ctx.stroke(stem, with: .color(FV.ice.opacity(0.85)), lineWidth: 1.3)

            // 九个节点，每节点两片饱满杏仁叶（外 22pt / 内 78%），向上收至 65%
            let nodes = 9
            for i in 0..<nodes {
                let t = Double(i) / Double(nodes - 1)
                let angle = (180.0 + 57.0 - 114.0 * t) * Double.pi / 180
                let p = CGPoint(x: center.x + r * CGFloat(cos(angle)),
                                y: center.y + r * CGFloat(sin(angle)))
                let shrink = CGFloat(1.0 - 0.35 * t)
                // 行进方向（沿弧向上）
                let travel = angle + Double.pi / 2
                leaf(&ctx, at: p, direction: travel - 40 * Double.pi / 180,
                     length: 22 * shrink)
                leaf(&ctx, at: p, direction: travel + 30 * Double.pi / 180,
                     length: 22 * 0.78 * shrink)
                if i == nodes - 1 {
                    leaf(&ctx, at: p, direction: travel, length: 18 * shrink)
                }
            }
        }
        .frame(width: 62, height: 118)
        .scaleEffect(x: mirrored ? -1 : 1, y: 1)
        .accessibilityHidden(true)
    }

    /// 一片杏仁叶：两头尖、中间最宽（宽 ≈ 长的 38%）
    private func leaf(_ ctx: inout GraphicsContext, at base: CGPoint,
                      direction: Double, length: CGFloat) {
        let dir = CGPoint(x: CGFloat(cos(direction)), y: CGFloat(sin(direction)))
        let perp = CGPoint(x: -dir.y, y: dir.x)
        let tip = CGPoint(x: base.x + dir.x * length, y: base.y + dir.y * length)
        let mid = CGPoint(x: base.x + dir.x * length * 0.5,
                          y: base.y + dir.y * length * 0.5)
        let halfW = length * 0.19
        var path = Path()
        path.move(to: base)
        path.addQuadCurve(
            to: tip,
            control: CGPoint(x: mid.x + perp.x * halfW, y: mid.y + perp.y * halfW)
        )
        path.addQuadCurve(
            to: base,
            control: CGPoint(x: mid.x - perp.x * halfW, y: mid.y - perp.y * halfW)
        )
        ctx.fill(path, with: .color(FV.ice.opacity(0.9)))
    }
}

// MARK: - 触感（规范：chip 切换与主胶囊用 soft impact，其余克制）

enum Haptics {
    static func soft() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }
}

// MARK: - 加载骨架（面纱占位，呼吸明暗；降低动态效果时静止）

struct SkeletonVeil: View {
    var height: CGFloat = 76
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dim = false

    var body: some View {
        RoundedRectangle(cornerRadius: FV.Radius.veil, style: .continuous)
            .fill(Color.white.opacity(dim ? 0.06 : 0.12))
            .overlay(
                RoundedRectangle(cornerRadius: FV.Radius.veil, style: .continuous)
                    .strokeBorder(
                        LinearGradient(colors: [FV.keylineTop, FV.keylineFoot],
                                       startPoint: .top, endPoint: .bottom),
                        lineWidth: 1
                    )
            )
            .frame(height: height)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                    dim = true
                }
            }
            .accessibilityHidden(true)
    }
}
