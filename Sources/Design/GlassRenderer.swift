import SwiftUI
import MetalKit
import UIKit

// MARK: - 纹理绘制辅助

private func glassUI(_ hex: UInt32, _ a: CGFloat = 1) -> UIColor {
    UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: a)
}

private func drawGlassText(_ str: String, x: CGFloat, y: CGFloat, size: CGFloat,
                           weight: UIFont.Weight, color: UIColor, align: Int = 0) {
    let a: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color,
    ]
    let ns = str as NSString
    let sz = ns.size(withAttributes: a)
    let ox = align == 1 ? x - sz.width / 2 : (align == 2 ? x - sz.width : x)
    ns.draw(at: CGPoint(x: ox, y: y), withAttributes: a)
}

private func drawGlassSymbol(_ name: String, cx: CGFloat, cy: CGFloat, pt: CGFloat,
                             weight: UIImage.SymbolWeight, color: UIColor) {
    let cfg = UIImage.SymbolConfiguration(pointSize: pt, weight: weight)
    guard let img = UIImage(systemName: name, withConfiguration: cfg)?
        .withTintColor(color, renderingMode: .alwaysOriginal) else { return }
    img.draw(at: CGPoint(x: cx - img.size.width / 2, y: cy - img.size.height / 2))
}

// MARK: - Shader（折射参数与参考一致，背景换黑胶画布纹理）

private let glassShaderSource = #"""
#include <metal_stdlib>
using namespace metal;

struct VOut { float4 position [[position]]; };

vertex VOut vmain(uint vid [[vertex_id]]) {
    VOut o;
    float2 p = float2(float((vid << 1) & 2), float(vid & 2));
    o.position = float4(p * 2.0 - 1.0, 0.0, 1.0);
    return o;
}

struct U {
    float4 view;    // W, H, px per pt, s
    float4 panel;   // cx, cy, hw, hh
    float4 panelP;  // radius, o, oc, tabA
    float4 bar;     // minX, minY, w, h
    float4 plus;    // cx, cy, r, rot
    float4 lens;    // cx, cy, hw, hh
    float4 lensP;   // la, mag, rest, selX
    float4 pfull;   // minX, minY, w, h
    float4 tileG;   // padX, colW, topPad, rowH
    float4 misc;    // tabScale, tabBlurPt, plusPress, tabPad
    float4 tp0;
    float4 tp1;
    float4 extra;   // tabCount, dark, 0, 0
    float4 ink;
    float4 accent;
};

#define FEEDP constant U &u, texture2d<float> feed, sampler sm
#define FEEDA u, feed, sm
#define L1P FEEDP, texture2d<float> tabT, texture2d<float> tileT, texture2d<float> plusT
#define L1A FEEDA, tabT, tileT, plusT

static float sdRR(float2 p, float2 c, float2 hs, float r) {
    r = min(r, min(hs.x, hs.y));
    float2 q = abs(p - c) - hs + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

static float aa(float d, float px) { return clamp(0.5 - d * px, 0.0, 1.0); }

static float3 feedAt(float2 p, float lod, FEEDP) {
    return feed.sample(sm, p / u.view.xy, level(lod)).rgb;
}

static float3 feedBlur(float2 p, float r, FEEDP) {
    float lod = log2(max(1.0, r * u.view.z * 0.9));
    float k = r * 0.8;
    float3 c = feedAt(p, lod, FEEDA) * 0.28;
    c += feedAt(p + float2(k, k * 0.45), lod, FEEDA) * 0.18;
    c += feedAt(p + float2(-k * 0.45, k), lod, FEEDA) * 0.18;
    c += feedAt(p + float2(-k, -k * 0.45), lod, FEEDA) * 0.18;
    c += feedAt(p + float2(k * 0.45, -k), lod, FEEDA) * 0.18;
    return c;
}

static float sdGlass(float2 p, constant U &u) {
    float a = sdRR(p, u.panel.xy, u.panel.zw, u.panelP.x);
    float b = length(p - u.plus.xy) - u.plus.z;
    return min(a, b);
}

// 预乘 alpha 输出：玻璃外只有阴影
static float4 layer1(float2 p, bool chroma, L1P) {
    float s = u.view.w, px = u.view.z;
    float d = sdGlass(p, u);
    float shadowA = 0.0;
    if (d > -1.0) {
        float ds = sdGlass(p - float2(0.0, 8.0 * s), u);
        float sh = 1.0 - smoothstep(-8.0 * s, 24.0 * s, ds);
        shadowA = (0.26 + 0.08 * u.panelP.z) * sh * sh
                + 0.12 * (1.0 - smoothstep(0.0, 2.5 * s, d));
    }
    if (d >= 1.0) return float4(0.0, 0.0, 0.0, shadowA);

    float2 e = float2(0.75, 0.0);
    float2 n = float2(sdGlass(p + e.xy, u) - sdGlass(p - e.xy, u),
                      sdGlass(p + e.yx, u) - sdGlass(p - e.yx, u));
    float nl = length(n);
    n = nl > 1e-4 ? n / nl : float2(0.0, -1.0);

    float oc = u.panelP.z;
    float bev = 17.0 * s;
    float x = 1.0 - clamp(-d / bev, 0.0, 1.0);
    float f = x * x;
    float K = 17.0 * s;
    float r = (1.5 + 2.6 * oc) * s;
    float3 g;
    if (chroma) {
        g.r = feedBlur(p - n * f * K * 0.82, r, FEEDA).r;
        g.g = feedBlur(p - n * f * K, r, FEEDA).g;
        g.b = feedBlur(p - n * f * K * 1.18, r, FEEDA).b;
    } else {
        g = feedBlur(p - n * f * K, r, FEEDA);
    }
    float3 milk = u.extra.y > 0.5 ? float3(0.10, 0.10, 0.12) : float3(1.0);
    float milkAmt = u.extra.y > 0.5 ? 0.10 + 0.20 * oc : 0.36 + 0.14 * oc;
    g = mix(g, milk, milkAmt);
    g += 0.16 * x * x * clamp(-n.y, 0.0, 1.0);
    g *= 1.0 - 0.14 * x * x * x * clamp(n.y, 0.0, 1.0);
    float rim = smoothstep(-1.7 * s, -0.3 * s, d);
    float spec = pow(abs(dot(n, normalize(float2(-0.55, -0.83)))), 2.5);
    g += rim * (0.20 + 0.75 * spec) * (u.extra.y > 0.5 ? 0.55 : 1.0);
    float rim2 = smoothstep(-4.5 * s, -1.2 * s, d) * (1.0 - rim);
    g += rim2 * 0.10 * spec;
    g = clamp(g, 0.0, 1.0);

    float tabA = u.panelP.w;
    float3 ink = u.ink.rgb;

    float rest = u.lensP.z * tabA;
    if (rest > 0.01) {
        float dp = sdRR(p, u.lens.xy, u.lens.zw, 999.0);
        float a = aa(dp, px) * rest;
        g = mix(g, u.accent.rgb, 0.08 * a);
        g = mix(g, float3(1.0), (u.extra.y > 0.5 ? 0.10 : 0.20) * a);
        g += smoothstep(-1.3 * s, -0.2 * s, dp) * a * 0.25;
        g = min(g, float3(1.0));
    }

    if (tabA > 0.01) {
        float tabW = (u.bar.z - 2.0 * u.misc.w) / u.extra.x;
        float i = clamp(floor((p.x - u.bar.x - u.misc.w) / tabW), 0.0, u.extra.x - 1.0);
        float2 ci = float2(u.bar.x + u.misc.w + tabW * (i + 0.5), u.bar.y + u.bar.w * 0.5);
        float near = clamp(1.0 - abs(u.lensP.w - i), 0.0, 1.0);
        float k = u.misc.x * (1.0 + 0.06 * near);
        float2 q = ci + (p - ci) / k;
        float2 uv = (q - u.bar.xy) / u.bar.zw;
        if (abs(q.x - ci.x) < tabW * 0.5 && uv.y > 0.0 && uv.y < 1.0) {
            float lod = log2(max(1.0, u.misc.y * px * 0.6));
            float a = tabT.sample(sm, uv, level(lod)).a * tabA * (0.82 + 0.18 * near);
            float3 base = mix(ink, float3(u.extra.y > 0.5 ? 0.62 : 0.40), (1.0 - near) * 0.45);
            float3 tint = mix(base, u.accent.rgb, near);
            g = mix(g, tint, a);
        }
    }

    float o = u.panelP.y;
    if (o > 0.02) {
        float dpn = sdRR(p, u.panel.xy, u.panel.zw, u.panelP.x);
        float2 lp = p - u.pfull.xy;
        float colf = floor((lp.x - u.tileG.x) / u.tileG.y);
        float rowf = floor((lp.y - u.tileG.z + 3.0 * s) / u.tileG.w);
        if (dpn < 0.0 && colf >= 0.0 && colf <= 3.0 && rowf >= 0.0 && rowf <= 1.0) {
            int idx = int(rowf) * 4 + int(colf);
            if (idx < 8) {
                float dl = ((1.0 - rowf) * 0.5 + (3.0 - colf) * 0.25) / 1.25;
                float local = clamp((o - dl * 0.34) / 0.66, 0.0, 1.25);
                float press = idx < 4 ? u.tp0[idx] : u.tp1[idx - 4];
                float l1 = min(local, 1.0);
                float sc = (0.5 + 0.5 * local) * (1.0 - 0.1 * press);
                float2 c0 = u.pfull.xy + float2(u.tileG.x + u.tileG.y * (colf + 0.5),
                                                u.tileG.z + u.tileG.w * rowf + 17.0 * s);
                float2 q = c0 + (p - c0 - float2(0.0, (1.0 - l1) * 14.0 * s)) / sc;
                float2 cmin = u.pfull.xy + float2(u.tileG.x + u.tileG.y * colf,
                                                  u.tileG.z + u.tileG.w * rowf - 3.0 * s);
                if (q.x > cmin.x && q.x < cmin.x + u.tileG.y && q.y > cmin.y && q.y < cmin.y + u.tileG.w) {
                    float lod = log2(max(1.0, (1.0 - l1) * 7.0 * s * px * 0.6));
                    float4 t = tileT.sample(sm, (q - u.pfull.xy) / u.pfull.zw, level(lod));
                    float a = min(1.0, local * 1.2);
                    g = g * (1.0 - t.a * a) + t.rgb * a;
                }
            }
        }
    }

    {
        float2 lp = p - u.plus.xy;
        float pp = u.misc.z;
        if (length(lp) < u.plus.z) g = mix(g, u.accent.rgb, 0.14 * pp + 0.07);
        float cr = cos(u.plus.w), sr = sin(u.plus.w);
        float2 q = float2(lp.x * cr + lp.y * sr, -lp.x * sr + lp.y * cr) / (1.0 - 0.1 * pp);
        float hb = 20.0 * s;
        if (abs(q.x) < hb && abs(q.y) < hb) {
            float a = plusT.sample(sm, q / (2.0 * hb) + 0.5).a;
            g = mix(g, u.accent.rgb, a);
        }
    }

    float cov = aa(d, px);
    float alpha = cov + shadowA * (1.0 - cov);
    return float4(g * cov, alpha);
}

fragment float4 fmain(VOut in [[stage_in]],
                      constant U &u [[buffer(0)]],
                      texture2d<float> feed [[texture(0)]],
                      texture2d<float> tabT [[texture(1)]],
                      texture2d<float> tileT [[texture(2)]],
                      texture2d<float> plusT [[texture(3)]],
                      sampler sm [[sampler(0)]]) {
    float px = u.view.z, s = u.view.w;
    float2 p = in.position.xy / px;

    float4 sc = layer1(p, true, L1A);

    float la = min(u.lensP.x, 1.0);
    if (la > 0.01) {
        float dl = sdRR(p, u.lens.xy, u.lens.zw, 999.0);
        float dls = sdRR(p - float2(0.0, 7.0 * s), u.lens.xy, u.lens.zw, 999.0);
        float sh = 1.0 - smoothstep(-9.0 * s, 17.0 * s, dls);
        float4 base = sc;
        base.rgb *= 1.0 - 0.30 * la * sh * sh;
        base.a = min(1.0, base.a + (1.0 - base.a) * 0.30 * la * sh * sh);
        if (dl < 1.0) {
            float2 e = float2(0.75, 0.0);
            float2 n = float2(
                sdRR(p + e.xy, u.lens.xy, u.lens.zw, 999.0) - sdRR(p - e.xy, u.lens.xy, u.lens.zw, 999.0),
                sdRR(p + e.yx, u.lens.xy, u.lens.zw, 999.0) - sdRR(p - e.yx, u.lens.xy, u.lens.zw, 999.0));
            float nl = length(n);
            n = nl > 1e-4 ? n / nl : float2(0.0, -1.0);
            float bev = u.lens.w * 0.80;
            float x = 1.0 - clamp(-dl / bev, 0.0, 1.0);
            float f = x * x * x;
            float K = u.lens.w * 0.80 * la;
            float2 q0 = u.lens.xy + (p - u.lens.xy) / u.lensP.y;
            float3 g;
            g.r = layer1(q0 - n * f * K * 0.76, false, L1A).r;
            g.g = layer1(q0 - n * f * K, false, L1A).g;
            g.b = layer1(q0 - n * f * K * 1.24, false, L1A).b;
            g = mix(g, float3(1.0), 0.04);
            g += 0.20 * x * x * clamp(-n.y, 0.0, 1.0);
            g *= 1.0 - 0.20 * x * x * x * clamp(n.y, 0.0, 1.0);
            float rim = smoothstep(-1.9 * s, -0.35 * s, dl);
            float spec = pow(abs(dot(n, normalize(float2(-0.55, -0.83)))), 2.0);
            g += rim * (0.26 + 0.74 * spec) * (u.extra.y > 0.5 ? 0.6 : 1.0);
            float rim2 = smoothstep(-6.0 * s, -1.6 * s, dl) * (1.0 - rim);
            g += rim2 * 0.16 * spec;
            g = clamp(g, 0.0, 1.0);
            float cov = aa(dl, px) * la;
            sc = mix(base, float4(g, 1.0), cov);
        } else {
            sc = base;
        }
    }
    return sc;
}
"""#

// MARK: - Renderer

final class GlassRenderer: NSObject, MTKViewDelegate {
    let engine: GlassEngine
    let tabs: [(icon: String, title: String)]
    let tiles: [(icon: String, name: String)]
    var dark: Bool
    weak var view: MTKView?

    let device: MTLDevice?
    var queue: MTLCommandQueue?
    var pipeline: MTLRenderPipelineState?
    var sampler: MTLSamplerState?

    var builtFor: CGSize = .zero
    var builtDark: Bool? = nil
    var feedTex: MTLTexture?
    var tabTex: MTLTexture?
    var tileTex: MTLTexture?
    var plusTex: MTLTexture?

    init(engine: GlassEngine, tabs: [(icon: String, title: String)],
         tiles: [(icon: String, name: String)], dark: Bool) {
        self.engine = engine
        self.tabs = tabs
        self.tiles = tiles
        self.dark = dark
        self.device = MTLCreateSystemDefaultDevice()
        super.init()
        guard let dev = device else { return }
        queue = dev.makeCommandQueue()
        do {
            let lib = try dev.makeLibrary(source: glassShaderSource, options: nil)
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = lib.makeFunction(name: "vmain")
            d.fragmentFunction = lib.makeFunction(name: "fmain")
            d.colorAttachments[0].pixelFormat = .bgra8Unorm
            pipeline = try dev.makeRenderPipelineState(descriptor: d)
        } catch {
            print("GLASS SHADER ERROR: \(error)")
        }
        let sd = MTLSamplerDescriptor()
        sd.minFilter = .linear
        sd.magFilter = .linear
        sd.mipFilter = .linear
        sd.sAddressMode = .clampToEdge
        sd.tAddressMode = .clampToEdge
        sampler = dev.makeSamplerState(descriptor: sd)
    }

    func wake() {
        DispatchQueue.main.async { [weak self] in
            self?.view?.isPaused = false
        }
    }

    func invalidateTextures() {
        builtFor = .zero
    }

    func makeTex(w: CGFloat, h: CGFloat, scale: CGFloat, draw: (CGContext) -> Void) -> MTLTexture? {
        guard let dev = device else { return nil }
        let pw = max(1, Int((w * scale).rounded(.up)))
        let ph = max(1, Int((h * scale).rounded(.up)))
        guard let cs = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: pw, height: ph, bitsPerComponent: 8, bytesPerRow: pw * 4,
                                  space: cs,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                                    | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        ctx.translateBy(x: 0, y: CGFloat(ph))
        ctx.scaleBy(x: scale, y: -scale)
        UIGraphicsPushContext(ctx)
        draw(ctx)
        UIGraphicsPopContext()
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: pw, height: ph, mipmapped: true)
        d.usage = [.shaderRead, .renderTarget]
        guard let tex = dev.makeTexture(descriptor: d), let data = ctx.data else { return nil }
        tex.replace(region: MTLRegionMake2D(0, 0, pw, ph), mipmapLevel: 0, withBytes: data, bytesPerRow: ctx.bytesPerRow)
        if tex.mipmapLevelCount > 1, let cb = queue?.makeCommandBuffer(), let bl = cb.makeBlitCommandEncoder() {
            bl.generateMipmaps(for: tex)
            bl.endEncoding()
            cb.commit()
        }
        return tex
    }

    func build(_ size: CGSize, _ scale: CGFloat) {
        builtFor = size
        builtDark = dark
        let L = GlassLayout(size, tabCount: tabs.count)
        let s = L.s
        let dark = self.dark

        // 背景纹理：雾灰画布 + 树莓光晕 + 黑胶暗团，玻璃折射它
        feedTex = makeTex(w: size.width, h: size.height, scale: scale) { c in
            let top = dark ? glassUI(0x1C1C1F) : glassUI(0xFFFFFF)
            let bottom = dark ? glassUI(0x111113) : glassUI(0xF2F0EC)
            if let cs = CGColorSpace(name: CGColorSpace.sRGB),
               let g = CGGradient(colorsSpace: cs, colors: [top.cgColor, bottom.cgColor] as CFArray, locations: nil) {
                c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            }
            // 树莓光晕（右上）
            let glowC = CGPoint(x: size.width * 0.85, y: size.height * 0.1)
            if let cs = CGColorSpace(name: CGColorSpace.sRGB),
               let g = CGGradient(colorsSpace: cs,
                                  colors: [glassUI(dark ? 0xE93D6E : 0xC21847, dark ? 0.30 : 0.10).cgColor,
                                           glassUI(dark ? 0xE93D6E : 0xC21847, 0).cgColor] as CFArray,
                                  locations: nil) {
                c.drawRadialGradient(g, startCenter: glowC, startRadius: 0,
                                     endCenter: glowC, endRadius: size.width * 0.75, options: [])
            }
            // 黑胶暗团（左下）+ 白色柔光（左上）
            let discC = CGPoint(x: size.width * 0.12, y: size.height * 1.05)
            if let cs = CGColorSpace(name: CGColorSpace.sRGB),
               let g = CGGradient(colorsSpace: cs,
                                  colors: [glassUI(0x17171A, dark ? 0.50 : 0.12).cgColor,
                                           glassUI(0x17171A, 0).cgColor] as CFArray,
                                  locations: nil) {
                c.drawRadialGradient(g, startCenter: discC, startRadius: 0,
                                     endCenter: discC, endRadius: size.width * 0.62, options: [])
            }
            let lightC = CGPoint(x: size.width * 0.1, y: 0)
            if let cs = CGColorSpace(name: CGColorSpace.sRGB),
               let g = CGGradient(colorsSpace: cs,
                                  colors: [glassUI(0xFFFFFF, dark ? 0.10 : 0.35).cgColor,
                                           glassUI(0xFFFFFF, 0).cgColor] as CFArray,
                                  locations: nil) {
                c.drawRadialGradient(g, startCenter: lightC, startRadius: 0,
                                     endCenter: lightC, endRadius: size.width * 0.8, options: [])
            }
        }

        tabTex = makeTex(w: L.bar.width, h: L.bar.height, scale: scale) { _ in
            for i in 0..<tabs.count {
                let p = L.tabCenter(Double(i))
                let cx = p.x - L.bar.minX, cy = p.y - L.bar.minY
                drawGlassSymbol(tabs[i].icon, cx: cx, cy: cy - 9 * s, pt: 19 * s,
                                weight: .semibold, color: .black)
                drawGlassText(tabs[i].title, x: cx, y: cy + 8 * s, size: 10.5 * s,
                              weight: .semibold, color: .black, align: 1)
            }
        }

        let pf = L.panelFull
        tileTex = makeTex(w: pf.width, h: pf.height, scale: scale) { c in
            let ink = dark ? glassUI(0xF4F2EE) : glassUI(0x17171A)
            for i in 0..<tiles.count {
                let c0 = L.tileCenter(i)
                let cx = c0.x - pf.minX, cy = c0.y - pf.minY
                let tr = CGRect(x: cx - 20 * s, y: cy - 17 * s, width: 40 * s, height: 34 * s)
                let path = UIBezierPath(roundedRect: tr, cornerRadius: 11.5 * s)
                glassUI(0xFFFFFF, dark ? 0.14 : 0.40).setFill()
                path.fill()
                c.saveGState()
                path.addClip()
                if let cs = CGColorSpace(name: CGColorSpace.sRGB),
                   let g = CGGradient(colorsSpace: cs,
                                      colors: [glassUI(0xFFFFFF, dark ? 0.20 : 0.55).cgColor,
                                               glassUI(0xFFFFFF, 0).cgColor] as CFArray,
                                      locations: nil) {
                    c.drawLinearGradient(g, start: CGPoint(x: tr.midX, y: tr.minY),
                                         end: CGPoint(x: tr.midX, y: tr.midY), options: [])
                }
                c.restoreGState()
                glassUI(0xFFFFFF, dark ? 0.35 : 0.85).setStroke()
                let stroke = UIBezierPath(roundedRect: tr.insetBy(dx: 0.4 * s, dy: 0.4 * s), cornerRadius: 11.1 * s)
                stroke.lineWidth = 0.8 * s
                stroke.stroke()
                drawGlassSymbol(tiles[i].icon, cx: cx, cy: cy, pt: 15.5 * s, weight: .medium, color: ink)
                drawGlassText(tiles[i].name, x: cx, y: cy + 22 * s, size: 10 * s, weight: .semibold,
                              color: ink.withAlphaComponent(0.92), align: 1)
            }
        }

        // 旧圆钮纹理保留占位（搜索已并入底栏胶囊，plus 圆在画布外不绘制）
        plusTex = makeTex(w: 40 * s, h: 40 * s, scale: scale) { _ in
            drawGlassSymbol("magnifyingglass", cx: 20 * s, cy: 14.5 * s, pt: 16.5 * s,
                            weight: .semibold, color: .black)
            drawGlassText("搜索", x: 20 * s, y: 25.5 * s, size: 9.5 * s,
                          weight: .semibold, color: .black, align: 1)
        }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let size = view.bounds.size
        guard size.width > 10, size.height > 10, let pipeline, let sampler, let queue else { return }
        let scale = max(1, view.drawableSize.width / size.width)
        if builtFor != size || builtDark != dark { build(size, scale) }
        guard let feedTex, let tabTex, let tileTex, let plusTex else { return }

        let e = engine
        e.update(CACurrentMediaTime())

        let L = GlassLayout(size, tabCount: tabs.count)
        let s = L.s
        let o = e.open.x
        let oc = clamp01(o)
        let lift = max(0, min(1.15, e.lift.x))
        let bh = L.bar.height

        let hgt = max(bh * 0.86, bh + (L.panelH - bh) * CGFloat(o))
        let squash = CGFloat(min(0, o)) * 10 * s
        let grow = CGFloat(lift) * 1.6 * s
        var panel = CGRect(x: L.bar.minX, y: L.bar.maxY - hgt, width: L.bar.width, height: hgt)
        panel = panel.insetBy(dx: -grow + squash, dy: -grow * 0.6)
        let wob = CGFloat(max(-1.5, min(1.5, e.open.v / 9))) * 2.2 * s
        panel = panel.insetBy(dx: -wob, dy: 0)
        let rad = min(panel.height / 2, bh / 2 + (31 * s - bh / 2) * CGFloat(smooth(oc * 1.8)))

        let vel = e.sel.v
        let stretch = 1 + CGFloat(min(0.5, abs(vel) * 0.055))
        let squashY = 1 - CGFloat(min(0.14, abs(vel) * 0.014))
        let lf = CGFloat(lift)
        let pw = (L.tabW - 4 * s) * (1 + 0.34 * lf) * stretch
        let ph = (bh - 11 * s) * (1 + 0.52 * lf) * squashY
        let pc0 = L.tabCenter(e.sel.x)
        let lead = CGFloat(max(-1, min(1, vel * 0.02))) * 3 * s
        let lensC = CGPoint(x: pc0.x + lead, y: pc0.y - lf * 1.5 * s)

        let pp = CGFloat(e.plusPress.x)
        let pr = L.plusR * (1 - 0.11 * pp) * (1 + CGFloat(max(-0.6, min(0.6, e.open.v / 12))) * 0.05)

        func v4(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> SIMD4<Float> {
            SIMD4<Float>(Float(a), Float(b), Float(c), Float(d))
        }
        func tp(_ i: Int) -> CGFloat { i < 8 ? CGFloat(e.tilePress[i].x) : 0 }
        let pf = L.panelFull
        let padX = 7 * s
        let ink: (CGFloat, CGFloat, CGFloat) = dark ? (0.957, 0.949, 0.933) : (0.090, 0.090, 0.102)
        let accent: (CGFloat, CGFloat, CGFloat) = dark ? (0.914, 0.239, 0.431) : (0.761, 0.094, 0.278)
        var u: [SIMD4<Float>] = [
            v4(size.width, size.height, scale, s),
            v4(panel.midX, panel.midY, panel.width / 2, panel.height / 2),
            v4(rad, CGFloat(o), CGFloat(oc), CGFloat(1 - smooth(o * 2.6))),
            v4(L.bar.minX, L.bar.minY, L.bar.width, L.bar.height),
            v4(L.plusC.x, L.plusC.y, pr, 0),
            v4(lensC.x, lensC.y, pw / 2, ph / 2),
            v4(lf, 1 + 0.30 * lf, max(0, 1 - lf), CGFloat(e.sel.x)),
            v4(pf.minX, pf.minY, pf.width, pf.height),
            v4(padX, (L.bar.width - 2 * padX) / 4, L.panelTopPad, L.rowH),
            v4(1 - 0.18 * CGFloat(oc), CGFloat(oc) * 7 * s, pp, L.tabPad),
            v4(tp(0), tp(1), tp(2), tp(3)),
            v4(tp(4), tp(5), tp(6), tp(7)),
            v4(CGFloat(tabs.count), dark ? 1 : 0, 0, 0),
            v4(ink.0, ink.1, ink.2, 1),
            v4(accent.0, accent.1, accent.2, 1),
        ]

        guard let drawable = view.currentDrawable,
              let rpd = view.currentRenderPassDescriptor,
              let cb = queue.makeCommandBuffer(),
              let enc = cb.makeRenderCommandEncoder(descriptor: rpd) else { return }
        enc.setRenderPipelineState(pipeline)
        enc.setFragmentBytes(&u, length: MemoryLayout<SIMD4<Float>>.stride * u.count, index: 0)
        enc.setFragmentTexture(feedTex, index: 0)
        enc.setFragmentTexture(tabTex, index: 1)
        enc.setFragmentTexture(tileTex, index: 2)
        enc.setFragmentTexture(plusTex, index: 3)
        enc.setFragmentSamplerState(sampler, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        enc.endEncoding()
        cb.present(drawable)
        cb.commit()

        // 静止后停帧，省电不占滚动
        if e.settled {
            view.isPaused = true
            e.last = nil
        }
    }
}
