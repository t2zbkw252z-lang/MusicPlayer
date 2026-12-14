import SwiftUI

// MARK: - 红心粒子喷射点赞反馈（heart-particle-spray-burst 适配）
// 参考是单 Canvas 全场景 demo（药丸 + 计数 + 自动循环）；这里只借鉴
// 其粒子喷射物理与时序，改进成播放页爱心的点赞反馈层：
// 点喜欢时从爱心位置扇形向上喷出红心与圆点，配合现有爱心 pop
// 与滚轮计数；取消喜欢不喷。不拦截触摸，Reduce Motion 不喷。
// 粒子参数与参考 drawBurst 逐项一致：
//   26 粒（18 红心 + 8 圆点）、阻力 drag 3.3、扇形角 ±0.95±0.2、
//   初速红心 135–335 / 圆点 150–365、延迟 0–0.09、
//   寿命红心 1.25–2.15 / 圆点 0.9–1.7、重力 10–34、轻微上浮 6/s、
//   摆动 sway 2–7、尺寸 0.10s 弹出后按 (1-p)^1.15 收缩。
// 光晕（exp(-3.4t)·0.5，半径 58→118 / 0.6s）与圆环涟漪
// （0.55s easeOut，半径 9→26）同参考。配色改项目树莓红系，
// 深色模式提亮（同 Theme.accent 的深浅两档）。

/// 点赞粒子层：trigger 每递增一次喷射一轮，约 2.7s 后自动卸载
/// TimelineView（平时零开销，不常驻逐帧渲染）。
struct HeartParticleBurst: View {
    let trigger: Int

    @State private var burstStart: Date?
    @State private var activeTrigger = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            if let burstStart, !reduceMotion {
                TimelineView(.animation) { timeline in
                    Canvas(rendersAsynchronously: false) { ctx, size in
                        draw(&ctx, size: size,
                             age: timeline.date.timeIntervalSince(burstStart),
                             seed: UInt64(bitPattern: Int64(activeTrigger)) &* 2654435761 &+ 77)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) { _, new in
            guard !reduceMotion else { return }
            activeTrigger = new
            burstStart = Date()
        }
        .task(id: activeTrigger) {
            guard burstStart != nil else { return }
            // 最长寿命 2.15 + 延迟 0.09，2.7s 后卸载停表
            try? await Task.sleep(nanoseconds: 2_700_000_000)
            if !Task.isCancelled { burstStart = nil }
        }
    }

    // 树莓红系（浅色同 Theme.accent 0xC21847，深色同 0xE93D6E）
    private var palette: (coral: HeartBurstRGB, red: HeartBurstRGB, deep: HeartBurstRGB) {
        if colorScheme == .dark {
            return (HeartBurstRGB(r: 1.0, g: 0.45, b: 0.52),
                    HeartBurstRGB(r: 0.91, g: 0.24, b: 0.43),
                    HeartBurstRGB(r: 0.76, g: 0.10, b: 0.28))
        }
        return (HeartBurstRGB(r: 0.98, g: 0.35, b: 0.45),
                HeartBurstRGB(r: 0.76, g: 0.09, b: 0.28),
                HeartBurstRGB(r: 0.55, g: 0.05, b: 0.18))
    }

    private func draw(_ ctx: inout GraphicsContext, size: CGSize, age: Double, seed: UInt64) {
        guard age >= 0, age < 2.6 else { return }
        let u = min(size.width, size.height) / 240.0
        let origin = CGPoint(x: size.width / 2, y: size.height / 2 - 4 * u)
        let colors = palette

        // 柔光晕（参考：exp(-dt·3.4)·0.5，半径 58+60·easeOut(dt/0.6)）
        if age < 1.2 {
            let g = exp(-age * 3.4) * 0.5
            let radius = (58 + 60 * heartBurstEaseOut(age / 0.6)) * u
            let rect = CGRect(x: origin.x - radius, y: origin.y - radius,
                              width: 2 * radius, height: 2 * radius)
            ctx.fill(Path(ellipseIn: rect),
                     with: .radialGradient(
                        Gradient(colors: [colors.red.color(g),
                                          colors.red.color(g * 0.25),
                                          colors.red.color(0)]),
                        center: origin, startRadius: 0, endRadius: radius))
        }

        drawBurst(&ctx, origin: origin, u: u, age: age, seed: seed, colors: colors)

        // 圆环涟漪（参考：0.55s easeOut，半径 9→26，线宽 2.6→0.3）
        if age < 0.55 {
            let p = heartBurstEaseOut(age / 0.55)
            let rr = (9 + 17 * p) * u
            ctx.stroke(
                Path(ellipseIn: CGRect(x: origin.x - rr, y: origin.y - rr,
                                       width: rr * 2, height: rr * 2)),
                with: .color(colors.coral.color(0.7 * (1 - p))),
                lineWidth: (2.6 * (1 - p) + 0.3) * u)
        }
    }

    /// 粒子喷射：物理与时序同参考 drawBurst 逐项一致
    private func drawBurst(_ ctx: inout GraphicsContext, origin: CGPoint, u: CGFloat,
                           age: Double, seed: UInt64,
                           colors: (coral: HeartBurstRGB, red: HeartBurstRGB, deep: HeartBurstRGB)) {
        var rng = HeartBurstRNG(seed)
        let count = 26
        let drag = 3.3
        for i in 0..<count {
            let isDot = i >= 18
            // 扇形向上喷射
            let ang = rng.range(-0.95, 0.95) + rng.range(-0.2, 0.2)
            let speed = isDot ? rng.range(150, 365) : rng.range(135, 335)
            let delay = rng.range(0, 0.09)
            let life = isDot ? rng.range(0.9, 1.7) : rng.range(1.25, 2.15)
            let base = isDot ? rng.range(0.9, 1.6) : rng.range(3.2, 7.6)
            let rot0 = rng.range(-0.45, 0.45)
            let wobF = rng.range(2.0, 4.5)
            let wobP = rng.range(0, 6.28)
            let swayA = rng.range(2, 7)
            let tint = rng.next()
            let grav = rng.range(10, 34)

            let a = age - delay
            if a <= 0 || a >= life { continue }
            let e = 1 - exp(-drag * a)
            let vx = sin(ang) * speed, vy = -cos(ang) * speed
            var x = vx / drag * e
            var y = vy / drag * e + grav * (a / drag - e / (drag * drag)) * drag
            x += sin(a * wobF + wobP) * swayA * heartBurstSmooth(a / 0.8)
            y -= 6 * a // 轻微上浮
            let p = a / life
            // 尺寸：快速弹出，随后缓慢收缩成小点
            let grow = heartBurstEaseOut(a / 0.10)
            let shrink = isDot ? (1 - 0.6 * p) : max(0.12, pow(1 - p, 1.15))
            let r = base * grow * shrink * u
            let alpha = min(1, (1 - p) * 3.2) * (isDot ? 0.85 : 1)
            let pos = CGPoint(x: origin.x + x * u, y: origin.y + y * u)
            let col = tint < 0.34 ? colors.coral : (tint < 0.8 ? colors.red : colors.deep)

            if isDot || r < 1.1 * u {
                let rr = max(r, 0.55 * u)
                ctx.fill(Path(ellipseIn: CGRect(x: pos.x - rr, y: pos.y - rr,
                                                width: rr * 2, height: rr * 2)),
                         with: .color(col.color(alpha)))
            } else {
                let rot = rot0 + sin(a * wobF * 0.8 + wobP) * 0.22
                let hp = heartBurstPath(center: pos, half: r, rotation: rot)
                ctx.fill(hp, with: .color(col.color(alpha)))
                if r > 3 * u {
                    let hl = CGRect(x: pos.x - r * 0.6, y: pos.y - r * 0.55,
                                    width: r * 0.4, height: r * 0.4)
                    ctx.fill(Path(ellipseIn: hl),
                             with: .color(Color.white.opacity(0.2 * alpha)))
                }
            }
        }
    }
}

// MARK: - 私有小件（均加前缀，private 类型只被 private 声明引用）

private struct HeartBurstRGB {
    var r, g, b: Double
    func color(_ a: Double = 1) -> Color {
        Color(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

/// 确定性 RNG（同参考 SeededRNG）
private struct HeartBurstRNG {
    var s: UInt64
    init(_ seed: UInt64) { s = seed &* 0x9E3779B97F4A7C15 | 1 }
    mutating func next() -> Double {
        s ^= s << 13; s ^= s >> 7; s ^= s << 17
        return Double(s % 1_000_000) / 1_000_000.0
    }
    mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * next() }
}

/// 红心路径（同参考 heartPath 曲线）
private func heartBurstPath(center: CGPoint, half r: CGFloat, rotation: CGFloat = 0) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: 0, y: 0.92))
    p.addCurve(to: CGPoint(x: -1, y: -0.22), control1: CGPoint(x: -0.32, y: 0.62), control2: CGPoint(x: -1, y: 0.22))
    p.addCurve(to: CGPoint(x: -0.5, y: -0.8), control1: CGPoint(x: -1, y: -0.56), control2: CGPoint(x: -0.8, y: -0.8))
    p.addCurve(to: CGPoint(x: 0, y: -0.5), control1: CGPoint(x: -0.27, y: -0.8), control2: CGPoint(x: -0.08, y: -0.68))
    p.addCurve(to: CGPoint(x: 0.5, y: -0.8), control1: CGPoint(x: 0.08, y: -0.68), control2: CGPoint(x: 0.27, y: -0.8))
    p.addCurve(to: CGPoint(x: 1, y: -0.22), control1: CGPoint(x: 0.8, y: -0.8), control2: CGPoint(x: 1, y: -0.56))
    p.addCurve(to: CGPoint(x: 0, y: 0.92), control1: CGPoint(x: 1, y: 0.22), control2: CGPoint(x: 0.32, y: 0.62))
    p.closeSubpath()
    let tf = CGAffineTransform(translationX: center.x, y: center.y)
        .rotated(by: rotation)
        .scaledBy(x: r, y: r)
    return p.applying(tf)
}

private func heartBurstClamp01(_ x: Double) -> Double { min(1, max(0, x)) }
private func heartBurstEaseOut(_ x: Double) -> Double {
    let c = heartBurstClamp01(x)
    return 1 - pow(1 - c, 3)
}
private func heartBurstSmooth(_ x: Double) -> Double {
    let c = heartBurstClamp01(x)
    return c * c * (3 - 2 * c)
}
