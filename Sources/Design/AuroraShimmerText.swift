import SwiftUI
import UIKit

// MARK: - 极光流光文字
// 适配自参考实现 aurora-shimmer-text：字形以电蓝火花出生，冷却经紫→玫瑰→琥珀
// 落定为主题墨色；棱镜光带周期扫过；手指划过重新点燃字形，点按重播。
// 时间/缓动参数与参考逐项一致（typeStep 0.068、冷却 0.78、光带 1.18 起 0.90 宽、
// 触摸衰减 exp(-t/0.45) 等）；去掉演示用的换词溶解，标题保持可读。
// 落定色：深色模式用参考的 restWhite，浅色模式用黑胶 ink。

@inline(__always) private func aClamp01(_ x: Double) -> Double { min(1, max(0, x)) }
@inline(__always) private func aSmooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
    let t = aClamp01((x - a) / (b - a))
    return t * t * (3 - 2 * t)
}
@inline(__always) private func aEaseOutCubic(_ x: Double) -> Double {
    let t = 1 - aClamp01(x)
    return 1 - t * t * t
}

private struct AuroraRGB {
    var r: Double, g: Double, b: Double
    func mix(_ o: AuroraRGB, _ t: Double) -> AuroraRGB {
        AuroraRGB(r: r + (o.r - r) * t, g: g + (o.g - g) * t, b: b + (o.b - b) * t)
    }
    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: 1) }
}

/// 0 = 刚点燃（电蓝）… 1 = 冷却落定
private func auroraFlare(_ p: Double, settled: AuroraRGB) -> AuroraRGB {
    let stops: [(Double, AuroraRGB)] = [
        (0.00, AuroraRGB(r: 0.27, g: 0.47, b: 1.00)),
        (0.20, AuroraRGB(r: 0.60, g: 0.42, b: 1.00)),
        (0.40, AuroraRGB(r: 1.00, g: 0.34, b: 0.50)),
        (0.60, AuroraRGB(r: 1.00, g: 0.58, b: 0.22)),
        (0.80, AuroraRGB(r: 1.00, g: 0.88, b: 0.72)),
        (1.00, settled),
    ]
    let x = aClamp01(p)
    for i in 1..<stops.count where x <= stops[i].0 {
        let (a, ca) = stops[i - 1]
        let (b, cb) = stops[i]
        return ca.mix(cb, (x - a) / (b - a))
    }
    return settled
}

private final class AuroraModel {
    var start = Date()
    var touch: CGPoint = .zero
    var touching = false
    var touchDown = Date.distantPast
    var touchUp = Date.distantPast

    private var cacheKey = ""
    private(set) var offsets: [CGFloat] = []
    private(set) var font = UIFont.systemFont(ofSize: 34, weight: .semibold)

    func prepare(text: String, fontSize: CGFloat, weight: UIFont.Weight) {
        let key = "\(text)|\(fontSize)|\(weight.rawValue)"
        guard key != cacheKey else { return }
        cacheKey = key
        font = UIFont.systemFont(ofSize: fontSize, weight: weight)
        let ns = text as NSString
        var arr: [CGFloat] = []
        for i in 0...ns.length {
            let sub = ns.substring(to: i)
            arr.append((sub as NSString).size(withAttributes: [.font: font, .kern: -0.2]).width)
        }
        offsets = arr
    }
}

struct AuroraShimmerText: View {
    let text: String
    var fontSize: CGFloat = 34
    var weight: UIFont.Weight = .semibold
    /// .center 搜索页空状态；.leading 首页大标题
    var alignment: HorizontalAlignment = .center

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var model = AuroraModel()

    private let T = 2.75
    private let typeStep = 0.068

    private var settled: AuroraRGB {
        colorScheme == .dark
            ? AuroraRGB(r: 0.93, g: 0.93, b: 0.94)
            : AuroraRGB(r: 0.090, g: 0.090, b: 0.102) // Theme.ink 浅色
    }

    var body: some View {
        Group {
            if reduceMotion {
                // 降级：静止极光渐变，不出生、不扫光
                Text(text)
                    .font(.system(size: fontSize,
                                  weight: weight == .bold ? .bold : .semibold))
                    .kerning(-0.2)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 0.27, green: 0.47, blue: 1.00),
                                Color(red: 0.60, green: 0.42, blue: 1.00),
                                Color(red: 1.00, green: 0.34, blue: 0.50),
                                settled.color,
                            ],
                            startPoint: .leading, endPoint: .trailing
                        )
                    )
                    .frame(height: fontSize * 1.45)
                    .frame(maxWidth: .infinity,
                           alignment: alignment == .leading ? .leading : .center)
            } else {
                animatedBody
            }
        }
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isStaticText)
    }

    private var animatedBody: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { tl in
            Canvas(opaque: false, rendersAsynchronously: false) { ctx, size in
                draw(&ctx, size: size, now: tl.date)
            }
        }
        .frame(height: fontSize * 1.45)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in
                    if !model.touching {
                        model.touching = true
                        model.touchDown = Date()
                    }
                    model.touch = v.location
                }
                .onEnded { v in
                    model.touching = false
                    model.touchUp = Date()
                    let d = hypot(v.translation.width, v.translation.height)
                    if d < 10, model.touchUp.timeIntervalSince(model.touchDown) < 0.3 {
                        model.start = Date() // 点按重播出生+光带
                    }
                }
        )
    }

    private func draw(_ ctx: inout GraphicsContext, size: CGSize, now: Date) {
        model.prepare(text: text, fontSize: fontSize, weight: weight)
        let font = Font(model.font)
        let xs = model.offsets
        guard xs.count > 1 else { return }
        let chars = Array(text)
        guard chars.count == xs.count - 1 else { return }

        let t = now.timeIntervalSince(model.start)
        let u = t.truncatingRemainder(dividingBy: T)
        let lineW = xs.last!
        let x0 = alignment == .leading ? 0 : (size.width - lineW) / 2
        let y = size.height / 2

        let bandP = (u - 1.18) / 0.90
        let bandOn = bandP > 0 && bandP < 1
        let bandX = x0 - 70 + (lineW + 140) * CGFloat(bandP)
        let bandW = Double(fontSize) * 1.9
        let bandGain = sin(aClamp01(bandP) * .pi)

        var touchGain = 0.0
        if model.touching {
            touchGain = aSmooth(0, 0.12, now.timeIntervalSince(model.touchDown))
        } else {
            touchGain = exp(-now.timeIntervalSince(model.touchUp) / 0.45)
            if touchGain < 0.01 { touchGain = 0 }
        }
        let touchR = Double(fontSize) * 2.6
        let rest = settled

        for i in 0..<chars.count {
            let ch = chars[i]
            let cx = x0 + xs[i]
            let cw = xs[i + 1] - xs[i]
            let mid = CGPoint(x: cx + cw / 2, y: y)

            let tau = t - (0.06 + Double(i) * typeStep)
            if tau <= 0 { continue }
            var alpha = aSmooth(0, 0.16, tau)
            var dy = 5.0 * (1 - aEaseOutCubic(tau / 0.42))
            var col = auroraFlare(tau / 0.78, settled: rest)
            if alpha < 0.004 || ch == " " { continue }
            alpha = min(1, alpha)

            var heat = 0.0
            var heatCol = rest
            if bandOn {
                let dx = Double(mid.x - bandX) / bandW
                let h = exp(-dx * dx) * bandGain * 0.9
                if h > heat { heat = h; heatCol = auroraFlare(0.34 - dx * 0.26, settled: rest) }
            }
            if touchGain > 0 {
                let dx = Double(mid.x - model.touch.x), dyy = Double(mid.y - model.touch.y)
                let d2 = (dx * dx + dyy * dyy) / (touchR * touchR)
                let h = exp(-d2) * touchGain
                if h > heat { heat = h; heatCol = auroraFlare(0.32 - dx / touchR * 0.3, settled: rest) }
                dy -= 3.0 * exp(-d2) * touchGain
            }
            if heat > 0.01 {
                col = col.mix(heatCol, heat)
            }

            let resolved = ctx.resolve(
                Text(String(ch)).font(font).kerning(-0.2).foregroundColor(col.color)
            )
            var g = ctx
            g.opacity = alpha
            g.draw(resolved, at: CGPoint(x: cx, y: y + dy), anchor: .leading)
        }
    }
}
