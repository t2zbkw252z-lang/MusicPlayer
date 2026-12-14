import SwiftUI
import MetalKit
import UIKit

/// 熔岩火焰粒子燃烧按钮（Flaming Ember Pill Button）。
///
/// 参考实现：stringers.io flaming-ember-pill-button（真机 60fps 实录验证）。
/// 火焰场是循环相位 T ∈ [0,1) 的纯函数，待机动画是数学上无缝的 5 秒循环。
/// 弹簧、时序与缓动参数与参考实现完全一致，仅做三处接入改造：
/// 1. 背景透明化：shader 不再输出不透明深色底，改为预乘 alpha
///    （火焰本体 + 暖色辉光 + 低 alpha 接触阴影），可放在浅色页面上；
/// 2. 尺寸参数化：按钮尺寸/圆角由组件参数传入（默认与参考一致 188×56）；
/// 3. 离屏暂停 + Reduce Motion 静态帧，省电。
struct EmberPillButton: View {
    var title: String
    var size: CGSize = CGSize(width: 188, height: 56)
    var action: () -> Void

    @State private var state = EmberState()
    @State private var pressed = false
    @State private var isVisible = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 圆角随高度等比缩放（参考 188×56 → 19）
    private var corner: CGFloat { 19 * size.height / 56 }
    /// Metal 画布：火焰向上溢出绘制，横向给辉光/风偏/爆裂留边。
    /// 宽度随按钮同步放大；高度保持 220pt，按钮中心按新高度重算，
    /// 火焰仍有约 148pt 的向上空间，不裁切。
    private var canvasSize: CGSize { CGSize(width: size.width + 180, height: 220) }
    /// 按钮中心距画布底部的距离（底部留 14pt 给辉光与接触阴影）
    private var centerFromBottom: CGFloat { 14 + size.height / 2 }
    /// 标签随按钮高度略放大：58pt 高时为 19pt，图标同步放大
    private var labelFontSize: CGFloat { min(20, max(18, size.height * 0.328)) }
    private var iconFontSize: CGFloat { labelFontSize * 0.84 }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "play.fill")
                .font(.system(size: iconFontSize, weight: .semibold))
                .foregroundStyle(Color(red: 1.0, green: 0.93, blue: 0.80))
            Text(title)
                .font(.system(size: labelFontSize, weight: .semibold, design: .rounded))
                .kerning(0.4)
                .foregroundStyle(Color(red: 1.0, green: 0.97, blue: 0.93))
                .lineLimit(1)
        }
        .shadow(color: Color(red: 0.45, green: 0.02, blue: 0.0).opacity(0.45), radius: 3, y: 1)
        .scaleEffect(pressed ? 0.955 : 1.0)
        .animation(.spring(response: 0.22, dampingFraction: 0.62), value: pressed)
        .frame(width: size.width, height: size.height)
        .background(alignment: .bottom) {
            EmberMetalView(
                state: state,
                buttonSize: size,
                corner: corner,
                centerFromBottom: centerFromBottom,
                isVisible: isVisible,
                reduceMotion: reduceMotion
            )
            .frame(width: canvasSize.width, height: canvasSize.height)
            .offset(y: 14)
            .allowsHitTesting(false)
        }
        .contentShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in
                    if !state.pressed {
                        state.pressed = true
                        pressed = true
                        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    }
                    // dragging sideways bends the flames like wind
                    state.windTarget = Float(max(-1, min(1, v.translation.width / 110)))
                    state.burstX = Float(max(-70, min(70, v.location.x - size.width / 2)))
                }
                .onEnded { v in
                    state.pressed = false
                    pressed = false
                    state.burstStart = CACurrentMediaTime()
                    state.burstSeed = Float.random(in: 1...50)
                    UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
                    // 滑出按钮范围太远松手不触发（参考实现无此逻辑，接入时补上）
                    let slop: CGFloat = 44
                    if v.location.x >= -slop, v.location.x <= size.width + slop,
                       v.location.y >= -slop, v.location.y <= size.height + slop {
                        action()
                    }
                }
        )
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }
}

// MARK: - 循环与共享交互状态（与参考实现一致）

private let kEmberLoop: Double = 5.0

/// Shared interaction state (written by gestures, read by renderer)
private final class EmberState {
    var pressed = false
    var press: Float = 0          // smoothed 0…1
    var heatBoost: Float = 0      // smoothed extra heat
    var windTarget: Float = 0
    var wind: Float = 0
    var burstStart: CFTimeInterval = -100
    var burstX: Float = 0
    var burstSeed: Float = 1
}

// MARK: - Metal source
// 与参考实现逐字一致，仅 shading 末段改为透明底预乘输出（见 fmain 尾部注释）。

private let emberShaderSource = """
#include <metal_stdlib>
using namespace metal;

struct U {
    float4 a; // res.xy, center.xy   (pixels)
    float4 b; // half.xy, corner, scale (points, px/pt)
    float4 c; // T, heat, wind, press
    float4 d; // burstAge, burstX, burstSeed, seconds
};

struct VOut {
    float4 pos [[position]];
    float2 uv;
};

vertex VOut vmain(uint vid [[vertex_id]]) {
    VOut o;
    float2 p = float2((vid << 1) & 2, vid & 2);
    o.pos = float4(p * 2.0 - 1.0, 0.0, 1.0);
    o.uv = p;
    return o;
}

static inline float4 hash4(float n) {
    return fract(sin(float4(n * 12.9898, n * 78.233, n * 37.719, n * 93.989) + float4(0.3, 1.7, 4.1, 2.9)) * 43758.5453);
}
static inline float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
static inline float smin(float a, float b, float k) {
    float h = max(k - fabs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}
static inline float sdBox(float2 p, float2 h, float r) {
    float2 q = fabs(p) - h + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

fragment float4 fmain(VOut in [[stage_in]], constant U &u [[buffer(0)]]) {
    const float TAU = 6.2831853;
    float2 res = u.a.xy;
    float scale = u.b.w;
    float2 hs = u.b.xy;
    float corner = u.b.z;
    float T = u.c.x, heat = u.c.y, wind = u.c.z, press = u.c.w;

    float2 p = float2(in.pos.x - u.a.z, u.a.w - in.pos.y) / scale;   // points, y up
    float2 pb = p / (1.0 - 0.045 * press);                            // pressed squish

    float dBtn = sdBox(pb, hs, corner);
    float d = dBtn;
    float dBody = dBtn;
    float hot = 0.0;   // how much of the surface belongs to free flame

    bool nearField = fabs(p.x) < hs.x + 120.0 && p.y > -hs.y - 30.0 && p.y < hs.y + 330.0;
    if (nearField) {
        // --- looping flame tongues & embers -------------------------------
        for (int i = 0; i < 66; i++) {
            float g = floor(float(i) / 3.0);
            float j = float(i) - g * 3.0;
            float4 h = hash4(g + 1.0);
            float4 h2 = hash4(g * 1.618 + 17.0);
            bool ember = h.z < 0.30;
            if (ember && j > 1.5) continue;
            float k = ember ? (2.0 + floor(h.x * 3.0)) : (3.0 + floor(h.x * 4.0));
            float lag = ember ? j * 0.43 : j * 0.085;
            float life = fract(T * k + h.y - lag);

            float r0 = ember ? mix(3.2, 6.6, h2.x) : mix(12.0, 21.0, h2.x);
            r0 *= ember ? (1.0 - 0.3 * j) : (1.0 - 0.24 * j);
            float grow = smoothstep(0.0, 0.14, life);
            float fade = ember ? pow(1.0 - life, 0.55) : pow(1.0 - life, 0.9);
            float r = r0 * grow * fade * (ember ? 1.0 : (0.86 + 0.14 * heat));
            if (r < 0.35) continue;

            float rise = (ember ? mix(80.0, 132.0, h2.y) : mix(34.0, 104.0, h2.y * h2.y)) * heat;
            float e = ember ? life * (1.25 - 0.25 * life) : life * (0.55 + 0.45 * life);
            float x0 = (h.w * 2.0 - 1.0) * (hs.x - 20.0);
            float m = 1.0 + floor(h2.z * 3.0);
            float sway = sin(TAU * (T * m + h2.w)) * (ember ? 13.0 : 8.0);
            float lean = (h2.w - 0.5) * (ember ? 56.0 : 64.0);
            float2 c;
            c.x = x0 + (sway + lean) * e + wind * rise * e * e * 1.1;
            c.y = hs.y - r0 * 0.75 + rise * e;

            float dp = length(pb - c) - r;
            float kk = ember ? 5.0 : 13.0;
            float before = d;
            d = smin(d, dp, kk);
            if (!ember) dBody = smin(dBody, dp + (r0 - r) * 2.2, kk);
            hot = max(hot, smoothstep(2.0, -6.0, dp) * (before > dp ? 1.0 : 0.6));
        }
        // --- tap burst: ballistic droplets --------------------------------
        float age = u.d.x;
        if (age < 1.5) {
            for (int i = 0; i < 16; i++) {
                float4 h = hash4(float(i) * 3.7 + u.d.z * 11.0);
                float life = age / mix(0.75, 1.35, h.w);
                if (life >= 1.0) continue;
                float vx = (h.x - 0.5) * 230.0;
                float vy = mix(210.0, 430.0, h.y);
                float2 c = float2(u.d.y + (h.z - 0.5) * 70.0 + vx * age + wind * 90.0 * age,
                                  hs.y - 6.0 + vy * age - 330.0 * age * age);
                float r = mix(4.0, 10.5, h.z) * pow(1.0 - life, 0.7) * smoothstep(0.0, 0.05, age);
                float dp = length(pb - c) - r;
                d = smin(d, dp, 9.0);
                hot = max(hot, smoothstep(2.0, -6.0, dp));
            }
        }
    }

    // ---------------- shading ----------------
    // 接入改造：参考实现在此合成不透明深色背景（vignette + 墙面辉光 + 接触阴影）。
    // 这里改为透明底：辉光与阴影只贡献 alpha，输出预乘颜色，
    // 火焰本体的颜色/粒子/时序/缓动与参考实现完全一致。
    float outD = max(dBody, 0.0);
    float glow = exp(-outD / 40.0) * 0.26 + exp(-outD / 10.0) * 0.16 + exp(-max(d, 0.0) / 5.0) * 0.10;
    glow *= 0.72 + 0.28 * heat;
    float glowA = clamp(glow * (0.75 + 0.25 * smoothstep(-hs.y, hs.y + 60.0, p.y)), 0.0, 1.0) * 0.75;
    float sh = exp(-pow(max(sdBox(pb + float2(0.0, 13.0), hs - float2(8.0, 6.0), corner), 0.0) / 13.0, 1.0));
    float shadowA = 0.30 * sh * smoothstep(hs.y * 0.4, -hs.y, p.y);

    // molten body colour: crimson base → vermilion → amber tips
    float hgt = clamp((p.y - hs.y) / 150.0, 0.0, 1.0);
    float3 crimson = float3(0.925, 0.155, 0.125);
    float3 vermil  = float3(1.0, 0.36, 0.10);
    float3 amber   = float3(1.0, 0.72, 0.24);
    float3 col = mix(crimson, vermil, smoothstep(0.02, 0.42, hgt));
    col = mix(col, amber, smoothstep(0.4, 1.0, hgt));
    // button face: gentle top-lit gradient
    float fy = clamp(pb.y / hs.y, -1.0, 1.0);
    col *= 0.93 + 0.09 * fy * (1.0 - smoothstep(0.0, 0.3, hgt));
    // hot core where the flame is thick
    float depth = clamp(-d / 16.0, 0.0, 1.0);
    float above = smoothstep(hs.y - 10.0, hs.y + 14.0, p.y);
    col += float3(0.10, 0.11, 0.03) * depth * above * hot;
    // thin bright rim on the liquid edge
    float rim = smoothstep(-3.2, -0.4, d) * (0.5 + 0.5 * above);
    col += float3(0.10, 0.07, 0.02) * rim;
    col += float3(0.10, 0.05, 0.02) * press;

    float aa = 0.75 / scale + 0.25;
    float inside = smoothstep(aa, -aa, d);
    // 背景层（预乘）：暖色辉光在上，接触阴影为黑色只贡献 alpha
    float bgA = glowA + shadowA * (1.0 - glowA);
    float3 bgPM = float3(1.0, 0.24, 0.07) * glowA;
    float outA = inside + bgA * (1.0 - inside);
    float3 outPM = col * inside + bgPM * (1.0 - inside);
    outPM += (hash21(in.pos.xy + u.d.w) - 0.5) / 255.0 * 1.5 * inside;
    return float4(outPM, outA);
}
"""

// MARK: - Renderer（时序/平滑系数与参考实现一致）

private final class EmberRenderer: NSObject, MTKViewDelegate {
    private let queue: MTLCommandQueue
    private var pipeline: MTLRenderPipelineState?
    private let state: EmberState
    private let buttonSize: CGSize
    private let corner: CGFloat
    private let centerFromBottom: CGFloat
    private let start = CACurrentMediaTime()
    private var last = CACurrentMediaTime()

    init?(view: MTKView, state: EmberState, buttonSize: CGSize, corner: CGFloat, centerFromBottom: CGFloat) {
        guard let dev = view.device, let q = dev.makeCommandQueue() else { return nil }
        queue = q
        self.state = state
        self.buttonSize = buttonSize
        self.corner = corner
        self.centerFromBottom = centerFromBottom
        super.init()
        do {
            let lib = try dev.makeLibrary(source: emberShaderSource, options: nil)
            let desc = MTLRenderPipelineDescriptor()
            desc.vertexFunction = lib.makeFunction(name: "vmain")
            desc.fragmentFunction = lib.makeFunction(name: "fmain")
            desc.colorAttachments[0].pixelFormat = view.colorPixelFormat
            // 透明底：预乘 alpha 混合
            let att = desc.colorAttachments[0]!
            att.isBlendingEnabled = true
            att.sourceRGBBlendFactor = .one
            att.destinationRGBBlendFactor = .oneMinusSourceAlpha
            att.sourceAlphaBlendFactor = .one
            att.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            pipeline = try dev.makeRenderPipelineState(descriptor: desc)
        } catch {
            print("EmberPill shader error: \(error)")
        }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let pipeline,
              let pass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let cmd = queue.makeCommandBuffer(),
              let enc = cmd.makeRenderCommandEncoder(descriptor: pass) else { return }

        let now = CACurrentMediaTime()
        let dt = Float(min(now - last, 0.05))
        last = now
        let t = now - start
        let T = Float(t.truncatingRemainder(dividingBy: kEmberLoop) / kEmberLoop)

        // critically-damped-ish smoothing of the interaction values
        let s = state
        s.press += ((s.pressed ? 1 : 0) - s.press) * min(1, dt * 16)
        s.heatBoost += ((s.pressed ? 0.55 : 0) - s.heatBoost) * min(1, dt * (s.pressed ? 7 : 2.4))
        s.wind += ((s.pressed ? s.windTarget : 0) - s.wind) * min(1, dt * 5)

        let burstAge = Float(now - s.burstStart)
        let afterGlow = 0.5 * exp(-burstAge * 2.2) * (burstAge >= 0 ? 1 : 0)
        let tau = 2 * Float.pi
        let breathe = 1.0 + 0.16 * sin(tau * T * 2 + 0.6) + 0.08 * sin(tau * T * 3 + 2.1)
        let autoWind = 0.10 * sin(tau * T + 1.0) + 0.05 * sin(tau * T * 2)
        let heat = breathe + s.heatBoost + afterGlow

        let size = view.drawableSize
        let scale = Float(size.width / max(view.bounds.width, 1))
        let cx = Float(size.width) * 0.5
        let cy = Float(size.height) - Float(centerFromBottom) * scale

        var u: [SIMD4<Float>] = [
            SIMD4(Float(size.width), Float(size.height), cx, cy),
            SIMD4(Float(buttonSize.width / 2), Float(buttonSize.height / 2), Float(corner), scale),
            SIMD4(T, heat, s.wind + autoWind, s.press),
            SIMD4(burstAge, s.burstX, s.burstSeed, Float(t.truncatingRemainder(dividingBy: 1.0)))
        ]
        enc.setRenderPipelineState(pipeline)
        enc.setFragmentBytes(&u, length: MemoryLayout<SIMD4<Float>>.stride * 4, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        enc.endEncoding()
        cmd.present(drawable)
        cmd.commit()
    }
}

private struct EmberMetalView: UIViewRepresentable {
    let state: EmberState
    let buttonSize: CGSize
    let corner: CGFloat
    let centerFromBottom: CGFloat
    let isVisible: Bool
    let reduceMotion: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator { var renderer: EmberRenderer? }

    func makeUIView(context: Context) -> MTKView {
        let v = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        v.colorPixelFormat = .bgra8Unorm
        v.preferredFramesPerSecond = 60
        v.isPaused = false
        v.enableSetNeedsDisplay = false
        v.framebufferOnly = true
        // 透明底接入
        v.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        v.isOpaque = false
        v.layer.isOpaque = false
        v.backgroundColor = .clear
        v.isUserInteractionEnabled = false
        context.coordinator.renderer = EmberRenderer(
            view: v, state: state, buttonSize: buttonSize,
            corner: corner, centerFromBottom: centerFromBottom
        )
        v.delegate = context.coordinator.renderer
        return v
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        if reduceMotion {
            // 静态一帧：暂停连续渲染，按需重绘
            uiView.isPaused = true
            uiView.enableSetNeedsDisplay = true
            uiView.setNeedsDisplay()
        } else {
            uiView.enableSetNeedsDisplay = false
            // 离屏（切 tab / 滚出）暂停，省电
            uiView.isPaused = !isVisible
        }
    }
}
