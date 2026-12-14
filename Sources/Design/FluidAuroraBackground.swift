import SwiftUI
import MetalKit
import simd

// MARK: - 流体极光动态背景（metal-fluid-aurora-bg 适配）
// 参考是近黑水面上一道蓝光丝带（Abyssal Silk）；这里保留其全部
// warp/veil/crease 数学与时序参数，只把写死的深蓝调色板换成
// 封面主色生成的色系 uniform，并改为半透明预乘输出，叠在
// SilkBackground 的丝绸渐变之上——浅色模式是明亮流体丝绸，
// 深色模式是深色辉光。切歌时调色板在渲染器内逐帧插值，不跳变。
// 弹簧/时序与参考逐项一致：
//   循环 5.3s 无缝；press 快进 8/s、慢熔出 2.0/s；触点跟随 18/s；
//   拖动漂移弹簧 k=38 c=9、goal 钳制 ±0.6、缩放 0.9；dt 钳 1/20；60fps。
// 手势取舍：背景层不抢触摸（isUserInteractionEnabled = false），
// 播放页按钮/进度条/下拉关闭优先；拖动漂移降级为自动流动，
// 涟漪改由切歌触发（参考的 ripple 数学与 press 熔出原样保留）。

private let fluidAuroraLoopSeconds: Double = 5.3

// MARK: - Shader（运行时编译）

private let fluidAuroraShaderSource = """
#include <metal_stdlib>
using namespace metal;

struct VOut { float4 pos [[position]]; };

struct U {
    float4 a;     // res.xy, phase (0..2pi), press
    float4 b;     // touch.xy, ripple.xy   (in p-space)
    float4 c;     // rippleAge, flow.xy, darkMix (0 light .. 1 dark)
    float4 deep;  // palette: deep tone
    float4 main;  // palette: saturated main
    float4 ice;   // palette: highlight
    float4 counter; // palette: counter-current (hue shifted)
    float4 misc;  // seedPhase, intensity, 0, 0
};

vertex VOut vmain(uint vid [[vertex_id]]) {
    float2 v = float2((vid << 1) & 2, vid & 2);
    VOut o;
    o.pos = float4(v * 2.0 - 1.0, 0.0, 1.0);
    return o;
}

static float hash21(float2 p) {
    float3 q = fract(float3(p.xyx) * float3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

// Slow, low-frequency domain warp. Every time term is an integer multiple of
// the loop phase, so the motion closes on itself exactly.
static float2 warp(float2 p, float th) {
    float2 w = p;
    w += 0.12 * float2(sin(1.9 * p.y + th + 0.6),        cos(1.6 * p.x - th + 1.9));
    w += 0.075 * float2(sin(2.7 * w.y - th + 2.4 + 1.2 * w.x), cos(3.1 * w.x + th + 0.3));
    w += 0.022 * float2(sin(5.1 * w.y + 2.0 * th + 1.0), cos(4.7 * w.x - 2.0 * th + 4.0));
    return w;
}

// Asymmetric soft ribbon profile: tight leading edge, long trailing veil.
static float veil(float s, float lead, float trail) {
    float sg = s < 0.0 ? lead : trail;
    return exp(-s * s / (sg * sg));
}

fragment float4 fmain(VOut in [[stage_in]], constant U &u [[buffer(0)]]) {
    float2 res = u.a.xy;
    // seedPhase: per-song phase offset, still exactly periodic
    float th = u.a.z + u.misc.x;
    float press = u.a.w;
    float dark = u.c.w;
    float2 p = (in.pos.xy - 0.5 * res) / res.y * 2.0;
    p.y = -p.y;
    float2 p0 = p;

    // --- interaction: finger pushes a soft lens into the light
    float2 d = p - u.b.xy;
    float dd = dot(d, d);
    p -= d * press * 0.45 * exp(-dd / 0.075);
    float sw = press * 0.7 * exp(-dd / 0.16);
    float cs = cos(sw), sn = sin(sw);
    p = u.b.xy + float2x2(cs, -sn, sn, cs) * (p - u.b.xy);

    // --- tap ripple: one expanding, decaying ring
    float age = u.c.x;
    float2 rd = p0 - u.b.zw;
    float rl = length(rd) + 1e-4;
    float front = rl - age * 0.85;
    float ring = sin(front * 22.0) * exp(-front * front / 0.02) * exp(-age * 1.7);
    p += rd / rl * ring * 0.028;

    // drag drifts the whole body of light
    p += u.c.yz;

    float2 w = warp(p, th);
    float breath = 0.5 + 0.5 * sin(th - 1.2);

    // --- main ribbon of light, leaning across the right of the frame
    float2 nA = normalize(float2(0.88, 0.34));
    float2 tA = float2(-nA.y, nA.x);
    float along = dot(w, tA);
    float sA = dot(w, nA) - 0.06 - 0.05 * sin(th + 0.4)
             + 0.10 * sin(1.8 * along + th + 1.0);
    float A = veil(sA, 0.22 + 0.04 * breath, 0.33 + 0.07 * breath);
    // light travelling slowly along the ribbon
    float run = 0.85 + 0.15 * sin(1.45 * along - th + 0.5);
    float lum = A * run * (0.90 + 0.10 * breath);

    // --- deep counter-current behind it, gives depth
    float2 nB = normalize(float2(0.55, -0.83));
    float sB = dot(w, nB) + 0.30 + 0.09 * sin(th + 2.6)
             + 0.16 * sin(1.5 * dot(w, float2(-nB.y, nB.x)) - th + 0.2);
    float B = veil(sB, 0.50, 0.36) * (0.75 + 0.25 * sin(th + 3.4));

    // --- two silk creases riding inside the ribbon
    float c1 = sA + 0.02 - 0.055 * sin(2.3 * along + th + 0.8);
    float c2 = sA - 0.20 - 0.070 * sin(1.9 * along - th + 2.9);
    float crease = exp(-c1 * c1 / 0.0110) * (0.5 + 0.5 * sin(1.7 * along + th + 4.0))
                 + 0.55 * exp(-c2 * c2 / 0.0200) * (0.5 + 0.5 * sin(1.3 * along - th + 1.2));
    crease *= A;

    // --- palette from cover color (uniforms), premultiplied veil output
    float3 deep = u.deep.rgb;
    float3 main = u.main.rgb;
    float3 ice = u.ice.rgb;
    float3 counter = u.counter.rgb;

    float3 col = float3(0.0);
    col += counter * B * (1.0 - 0.8 * A) * 0.35;
    col += deep * B * 0.35;
    col += deep * smoothstep(0.02, 0.75, lum) * 0.80;
    col += main * pow(lum, 1.8) * 1.05;
    col += ice * pow(lum, 5.0) * 0.45;
    col += mix(main, ice, 0.55) * crease * pow(lum, 1.3) * 0.42;

    // finger glow + ripple crest
    col += mix(main, ice, 0.4) * press * exp(-dot(p0 - u.b.xy, p0 - u.b.xy) / 0.035) * 0.30;
    col += ice * max(ring, 0.0) * 0.22;

    // vignette, filmic shoulder
    float2 vp = p0 * float2(0.9, 0.55);
    col *= clamp(1.0 - 0.24 * dot(vp, vp), 0.0, 1.0);
    col = max(col, 0.0);
    col = 1.0 - exp(-col * 1.40);
    col = pow(col, float3(1.05));

    // veil alpha: light silk stays bright and clear, dark silk glows deeper
    float alphaLight = clamp(0.10 + lum * 0.48 + B * 0.14 + crease * 0.10, 0.0, 0.70);
    float alphaDark = clamp(0.28 + lum * 0.62 + B * 0.30 + crease * 0.12, 0.0, 0.92);
    float alpha = mix(alphaLight, alphaDark, dark) * u.misc.y;

    // static grain: kills banding in the gradients
    float gr = hash21(in.pos.xy) + hash21(in.pos.xy + 17.31) - 1.0;
    col += gr * (1.5 / 255.0);

    col = clamp(col, 0.0, 1.0);
    return float4(col * alpha, alpha);
}
"""

// MARK: - Renderer

private struct FluidAuroraUniforms {
    var a: SIMD4<Float> = .zero
    var b: SIMD4<Float> = SIMD4(0, 0, 0, 0)
    var c: SIMD4<Float> = SIMD4(99, 0, 0, 0)
    var deep: SIMD4<Float> = SIMD4(0.2, 0.4, 0.9, 1)
    var main: SIMD4<Float> = SIMD4(0.1, 0.5, 1, 1)
    var ice: SIMD4<Float> = SIMD4(1, 1, 1, 1)
    var counter: SIMD4<Float> = SIMD4(0.3, 0.3, 0.8, 1)
    var misc: SIMD4<Float> = SIMD4(0, 1, 0, 0)
}

// 不能 private：FluidAuroraBackground.Coordinator 的 internal 属性引用本类型，
// private 会报 "property must be declared fileprivate because its type uses a private type"
final class FluidAuroraRenderer: NSObject, MTKViewDelegate {
    let queue: MTLCommandQueue
    var pipeline: MTLRenderPipelineState?
    private var uniforms = FluidAuroraUniforms()
    let start = CACurrentMediaTime()
    var last = CACurrentMediaTime()

    // interaction state (view points) — 背景不抢触摸，涟漪由切歌触发，
    // touching 恒为 false，拖动漂移弹簧保留原参数但 goal 恒为零
    var touching = false
    var touchPoint: CGPoint = .zero
    var dragDelta: CGSize = .zero
    var rippleStart: CFTimeInterval = -100
    var ripplePoint: CGPoint = .zero
    /// 切歌涟漪的 press 脉冲：置 1 后按参考熔出速率 2.0/s 衰减
    private var pressPulse: Float = 0

    private var press: Float = 0
    private var flow = SIMD2<Float>(0, 0)
    private var flowVel = SIMD2<Float>(0, 0)
    private var touchP = SIMD2<Float>(0, 0)

    // 调色板/明暗/种子相位：当前值逐帧向目标插值，切歌不跳变
    var targetPalette: [SIMD4<Float>] = []
    var targetDark: Float = 0
    var targetSeedPhase: Float = 0
    private var palette: [SIMD4<Float>] = []
    private var darkMix: Float = 0
    private var seedPhase: Float = 0
    private var paletteInitialized = false
    /// Reduce Motion：调色板直接到位、只画静止一帧
    var snapPalette = false

    init?(view: MTKView) {
        guard let dev = MTLCreateSystemDefaultDevice(), let q = dev.makeCommandQueue() else { return nil }
        queue = q
        super.init()
        view.device = dev
        view.colorPixelFormat = .bgra8Unorm
        // 透明底：预乘 alpha 叠在丝绸渐变上
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        view.isOpaque = false
        view.layer.isOpaque = false
        view.preferredFramesPerSecond = 60
        view.isPaused = false
        view.enableSetNeedsDisplay = false
        view.framebufferOnly = true
        view.isUserInteractionEnabled = false
        do {
            let lib = try dev.makeLibrary(source: fluidAuroraShaderSource, options: nil)
            let desc = MTLRenderPipelineDescriptor()
            desc.vertexFunction = lib.makeFunction(name: "vmain")
            desc.fragmentFunction = lib.makeFunction(name: "fmain")
            desc.colorAttachments[0].pixelFormat = view.colorPixelFormat
            desc.colorAttachments[0].isBlendingEnabled = true
            desc.colorAttachments[0].rgbBlendOperation = .add
            desc.colorAttachments[0].alphaBlendOperation = .add
            desc.colorAttachments[0].sourceRGBBlendFactor = .one
            desc.colorAttachments[0].sourceAlphaBlendFactor = .one
            desc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
            desc.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
            pipeline = try dev.makeRenderPipelineState(descriptor: desc)
        } catch {
            print("FluidAurora shader error: \(error)")
        }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    /// 切歌涟漪：从画面中上部扩散一圈，press 脉冲同步熔出
    func triggerRipple(in bounds: CGSize) {
        ripplePoint = CGPoint(x: bounds.width * 0.62, y: bounds.height * 0.34)
        touchPoint = ripplePoint
        rippleStart = CACurrentMediaTime()
        pressPulse = 1
    }

    private func toP(_ pt: CGPoint, _ b: CGSize) -> SIMD2<Float> {
        guard b.height > 0 else { return .zero }
        return SIMD2(Float((pt.x - b.width * 0.5) / b.height * 2), Float(-(pt.y - b.height * 0.5) / b.height * 2))
    }

    func draw(in view: MTKView) {
        guard let pipeline,
              let drawable = view.currentDrawable,
              let pass = view.currentRenderPassDescriptor,
              let cmd = queue.makeCommandBuffer(),
              let enc = cmd.makeRenderCommandEncoder(descriptor: pass) else { return }

        let now = CACurrentMediaTime()
        let dt = Float(min(now - last, 1.0 / 20.0))
        last = now
        let size = view.drawableSize
        let bounds = view.bounds.size

        let t = (now - start).truncatingRemainder(dividingBy: fluidAuroraLoopSeconds) / fluidAuroraLoopSeconds
        // press: quick in, slow melt out（切歌脉冲走同一熔出速率）
        pressPulse *= exp(-2.0 * dt)
        let target: Float = touching ? 1 : pressPulse
        press += (target - press) * (1 - exp(-(touching ? 8 : 2.0) * dt))
        if touching {
            let goal = toP(touchPoint, bounds)
            touchP += (goal - touchP) * (1 - exp(-18 * dt))
        } else {
            let goal = toP(touchPoint, bounds)
            touchP += (goal - touchP) * (1 - exp(-18 * dt))
        }
        // drag drifts the water, springs home on release
        var goal = SIMD2<Float>(0, 0)
        if touching, bounds.height > 0 {
            goal = SIMD2(-Float(dragDelta.width), Float(dragDelta.height)) / Float(bounds.height) * 0.9
            goal = simd_clamp(goal, SIMD2(repeating: -0.6), SIMD2(repeating: 0.6))
        }
        flowVel += ((goal - flow) * 38 - flowVel * 9) * dt
        flow += flowVel * dt

        // 调色板插值：约 0.7s 平滑过渡到新歌色系（与丝绸渐变动画同节奏）
        if !targetPalette.isEmpty {
            if !paletteInitialized || snapPalette {
                palette = targetPalette
                darkMix = targetDark
                seedPhase = targetSeedPhase
                paletteInitialized = true
            } else {
                let k = 1 - exp(-3.2 * dt)
                for i in palette.indices where i < targetPalette.count {
                    palette[i] += (targetPalette[i] - palette[i]) * k
                }
                darkMix += (targetDark - darkMix) * k
                // 相位走最短弧，避免绕远路
                var dPhase = targetSeedPhase - seedPhase
                while dPhase > .pi { dPhase -= 2 * .pi }
                while dPhase < -.pi { dPhase += 2 * .pi }
                seedPhase += dPhase * k
            }
        }

        let rp = toP(ripplePoint, bounds)
        uniforms.a = SIMD4(Float(size.width), Float(size.height), Float(t * 2 * .pi), press)
        uniforms.b = SIMD4(touchP.x, touchP.y, rp.x, rp.y)
        uniforms.c = SIMD4(Float(min(now - rippleStart, 50)), flow.x, flow.y, darkMix)
        if palette.count >= 4 {
            uniforms.deep = palette[0]
            uniforms.main = palette[1]
            uniforms.ice = palette[2]
            uniforms.counter = palette[3]
        }
        uniforms.misc = SIMD4(seedPhase, 1, 0, 0)

        enc.setRenderPipelineState(pipeline)
        enc.setFragmentBytes(&uniforms, length: MemoryLayout<FluidAuroraUniforms>.stride, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        enc.endEncoding()
        cmd.present(drawable)
        cmd.commit()
    }
}

// MARK: - SwiftUI bridge

/// 流体动态层：叠在丝绸渐变之上，不拦截任何触摸。
/// palette 为封面色系四色（deep/main/ice/counter），seed 变化触发涟漪；
/// active 为 false（页面不可见/App 非活跃）时暂停渲染；
/// reduceMotion 时只渲染静止一帧。
struct FluidAuroraBackground: UIViewRepresentable {
    var palette: [Color]
    var dark: Bool
    var seed: String?
    var active: Bool
    var reduceMotion: Bool

    final class Coordinator {
        var renderer: FluidAuroraRenderer?
        var lastSeed: String?
        var hasAppeared = false
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView()
        view.isUserInteractionEnabled = false
        context.coordinator.renderer = FluidAuroraRenderer(view: view)
        view.delegate = context.coordinator.renderer
        context.coordinator.lastSeed = seed
        apply(to: view, coordinator: context.coordinator, initial: true)
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        apply(to: uiView, coordinator: context.coordinator, initial: false)
    }

    private func apply(to view: MTKView, coordinator: Coordinator, initial: Bool) {
        guard let renderer = coordinator.renderer else {
            view.isHidden = true // Metal 不可用：只留静态丝绸
            return
        }
        renderer.targetPalette = palette.map(Self.simdColor)
        renderer.targetDark = dark ? 1 : 0
        renderer.targetSeedPhase = Self.seedPhase(for: seed)
        renderer.snapPalette = reduceMotion

        // 切歌（seed 变化且非首次出现）触发涟漪
        if !initial, coordinator.hasAppeared, coordinator.lastSeed != seed {
            if !reduceMotion {
                renderer.triggerRipple(in: view.bounds.size)
            }
        }
        coordinator.lastSeed = seed
        coordinator.hasAppeared = true

        if reduceMotion {
            // 静止一帧：暂停连续渲染，状态变化时手动重绘
            view.enableSetNeedsDisplay = true
            view.isPaused = true
            view.setNeedsDisplay()
        } else {
            view.enableSetNeedsDisplay = false
            view.isPaused = !active
        }
    }

    private static func simdColor(_ color: Color) -> SIMD4<Float> {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        return SIMD4(Float(r), Float(g), Float(b), 1)
    }

    /// 歌曲种子 → 相位偏移（FNV-1a，同歌恒定）
    private static func seedPhase(for seed: String?) -> Float {
        var hash: UInt64 = 1469598103934665603
        for byte in (seed ?? "silk").utf8 {
            hash ^= UInt64(byte)
            hash &*= 1099511628211
        }
        return Float(hash % 6283) / 1000 // 0 .. 2π
    }
}
