import SwiftUI

// MARK: - 液态融合搜索栏
// 适配自参考实现 gooey-search-bar：两个液态体（搜索体 + 提示体）用 Canvas
// 模糊 + alpha 阈值融合成 metaball 表面，每条边缘由独立弹簧驱动——
// 展开时搜索体右缘先漫过去吞掉提示体，提示体左缘随后松开、凝成取消圆钮；
// 收回时取消珠先爆回左侧，输入框被拉着跟上。弹簧/时序参数与参考逐项一致：
// 展开 sR spring(0.46, 0.70)、tL spring(0.68, 0.74)；
// 收回 tL spring(0.44, 0.72)、sR spring(0.66, 0.72)；
// 输入框 easeOut 0.34 delay 0.16 进、easeOut 0.14 出；
// 取消图标旋转 -120°→0、scale 0.4→1（closeT = (tL-0.45)/0.55）；
// 拉伸变薄 thin = 3.2*pull + 1.2*transit，中间液珠半径 11*transit。
// 参考的 Tab 指示器双弹簧（lead 0.34/0.80、trail 0.58/0.66）是标签页专属，
// 本项目搜索栏没有标签页，不搬；双边缘液态机制由 sR/tL 两弹簧承担。

private struct GooeyMetrics {
    let W: CGFloat
    let H: CGFloat = 52
    let gap: CGFloat = 12
    var searchCenter: CGPoint { CGPoint(x: H / 2, y: H / 2) }
    var closeCenter: CGPoint { CGPoint(x: W - H / 2, y: H / 2) }
    var fieldX: CGFloat { 46 }
    var fieldWidth: CGFloat { W - H - gap - 46 - 14 }
}

@inline(__always) private func gooC01(_ v: CGFloat) -> CGFloat { min(max(v, 0), 1) }
@inline(__always) private func gooMix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
    a + (b - a) * t
}

struct GooeySearchBar: View {
    @Binding var query: String
    var loading: Bool = false
    var onSubmit: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false
    @FocusState private var focused: Bool
    /// 搜索体右缘 0→1
    @State private var sR: CGFloat = 0
    /// 提示体左缘 0→1（凝成取消钮）
    @State private var tL: CGFloat = 0

    @ScaledMetric(relativeTo: .subheadline) private var fieldFontSize: CGFloat = 15

    var body: some View {
        GeometryReader { geo in
            let m = GooeyMetrics(W: geo.size.width)
            ZStack(alignment: .topLeading) {
                GooeyBarBody(sR: sR, tL: tL, m: m, loading: loading)
                field(m)
                hitAreas(m)
            }
            .frame(width: m.W, height: m.H)
        }
        .frame(height: 52)
        .onChange(of: focused) { _, isFocused in
            // 失焦且没输入：液态收回紧凑胶囊；有输入保留展开态看结果
            if !isFocused, expanded, query.isEmpty {
                setExpanded(false)
            }
        }
    }

    // MARK: 输入框（展开后液态融合进出）

    private func field(_ m: GooeyMetrics) -> some View {
        HStack(spacing: 0) {
            TextField("歌名 / 歌手，想听什么搜什么", text: $query)
                .font(.system(size: fieldFontSize))
                .foregroundStyle(Theme.ink)
                .tint(Theme.accent)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($focused)
                .onSubmit { onSubmit() }
                .accessibilityLabel("搜索歌名或歌手")
            if !query.isEmpty {
                Button {
                    query = ""
                    focused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.ink3)
                        .frame(width: Theme.minTouch, height: Theme.minTouch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清除搜索")
            }
        }
        .frame(width: m.fieldWidth, height: m.H, alignment: .leading)
        .offset(x: m.fieldX + (expanded ? 0 : -14))
        .opacity(expanded ? 1 : 0)
        .blur(radius: expanded || reduceMotion ? 0 : 5)
        .animation(expanded
                   ? .easeOut(duration: 0.34).delay(0.16)
                   : .easeOut(duration: 0.14),
                   value: expanded)
        .allowsHitTesting(expanded)
        .accessibilityHidden(!expanded)
    }

    // MARK: 触控区（真 Button，VoiceOver 可达）

    @ViewBuilder
    private func hitAreas(_ m: GooeyMetrics) -> some View {
        if expanded {
            Button {
                setExpanded(false)
            } label: {
                Color.clear
                    .frame(width: m.H, height: m.H)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .position(m.closeCenter)
            .accessibilityLabel("取消搜索")
        } else {
            Button {
                setExpanded(true, focus: true)
            } label: {
                Color.clear
                    .frame(width: m.W, height: m.H)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .position(x: m.W / 2, y: m.H / 2)
            .accessibilityLabel("搜索，点按展开")
        }
    }

    // MARK: 编排（参数同参考 setExpanded）

    private func setExpanded(_ on: Bool, focus: Bool = false) {
        guard on != expanded else { return }
        if reduceMotion {
            // 降级：普通展开，不拉液态
            withAnimation(.easeInOut(duration: 0.2)) {
                sR = on ? 1 : 0
                tL = on ? 1 : 0
            }
        } else if on {
            withAnimation(.spring(response: 0.46, dampingFraction: 0.70)) { sR = 1 }
            withAnimation(.spring(response: 0.68, dampingFraction: 0.74)) { tL = 1 }
        } else {
            withAnimation(.spring(response: 0.44, dampingFraction: 0.72)) { tL = 0 }
            withAnimation(.spring(response: 0.66, dampingFraction: 0.72)) { sR = 0 }
        }
        expanded = on
        if on {
            if focus { focused = true }
        } else {
            focused = false
            Task {
                try? await Task.sleep(for: .seconds(0.2))
                if !expanded { query = "" }
            }
        }
    }
}

// MARK: - 液态体（Animatable，每帧按弹簧值重绘）

private struct GooeyBarBody: View, Animatable {
    var sR: CGFloat
    var tL: CGFloat
    let m: GooeyMetrics
    let loading: Bool

    @Environment(\.colorScheme) private var colorScheme

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(sR, tL) }
        set { sR = newValue.first; tL = newValue.second }
    }

    var body: some View {
        let W = m.W, H = m.H

        let searchRight = gooMix(H, W - H - m.gap, sR)
        let hintLeft = min(gooMix(H + m.gap, W - H, tL), W - H * 0.72)
        let pull = min(abs(sR - tL), 1)
        let transit = sin(.pi * gooC01((sR + tL) / 2))
        let thin = 3.2 * pull + 1.2 * transit
        let searchRect = CGRect(x: 0, y: thin * 0.5,
                                width: max(searchRight, H * 0.8), height: H - thin)
        let hintRect = CGRect(x: hintLeft, y: thin * 0.5,
                              width: W - hintLeft, height: H - thin)
        let beadR = 11 * transit
        let beadX = (searchRight + hintLeft) / 2
        let bead = CGRect(x: beadX - beadR, y: H / 2 - beadR,
                          width: beadR * 2, height: beadR * 2)
        let bodies = [searchRect, hintRect, bead]

        let hintOpacity = 1 - gooC01(tL * 2.1)
        let closeT = gooC01((tL - 0.45) / 0.55)
        let dark = colorScheme == .dark

        return ZStack(alignment: .topLeading) {
            GooSurface(
                rects: bodies, blur: 6.5,
                top: dark ? Color(red: 0.165, green: 0.165, blue: 0.195)
                          : Color(red: 1.0, green: 1.0, blue: 1.0),
                bottom: dark ? Color(red: 0.105, green: 0.105, blue: 0.125)
                             : Color(red: 0.945, green: 0.933, blue: 0.910),
                rim: dark ? 0.16 : 0.5
            )
            .shadow(color: .black.opacity(dark ? 0.55 : 0.10), radius: 16, y: 10)

            // 提示字：被搜索体吞没时右移、模糊、淡出（同参考标签被吞）
            Text("想听什么搜什么")
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.ink2)
                .fixedSize()
                .position(x: (hintLeft + W) / 2 + gooC01(tL) * 26, y: H / 2)
                .opacity(hintOpacity)
                .blur(radius: gooC01(tL) * 5)
                .mask(alignment: .topLeading) {
                    Path(roundedRect: hintRect.insetBy(dx: 2, dy: 0), cornerRadius: H / 2)
                        .fill(.white)
                        .frame(width: W, height: H)
                }

            // 放大镜 / 加载圈：原地呼吸
            Group {
                if loading {
                    ProgressView()
                        .tint(Theme.accent)
                        .scaleEffect(0.85)
                } else {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.ink.opacity(0.92))
                }
            }
            .scaleEffect(1 - 0.14 * transit)
            .position(x: H / 2 + gooC01(sR) * -1, y: H / 2)

            // 取消 ×：从液珠中凝出来
            Image(systemName: "xmark")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.ink.opacity(0.92))
                .rotationEffect(.degrees(Double(1 - tL) * -120))
                .scaleEffect(gooMix(0.4, 1, closeT))
                .opacity(closeT)
                .position(x: W - H / 2, y: H / 2)
        }
        .frame(width: W, height: H)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Metaball 渲染（同参考）

/// 圆角液块模糊后 alpha 阈值化，融合成一块液态表面。
private struct GooCanvas: View {
    var rects: [CGRect]
    var blur: CGFloat
    var pad: CGFloat = 28

    var body: some View {
        Canvas(rendersAsynchronously: false) { ctx, _ in
            ctx.addFilter(.alphaThreshold(min: 0.5, color: .white))
            ctx.addFilter(.blur(radius: blur))
            ctx.drawLayer { layer in
                layer.translateBy(x: pad, y: pad)
                for r in rects where r.width > 1 && r.height > 1 {
                    let radius = min(r.width, r.height) / 2
                    layer.fill(Path(roundedRect: r, cornerRadius: radius, style: .circular),
                               with: .color(.white))
                }
            }
        }
        .padding(-pad)
    }
}

/// 液态剪影填竖向渐变 + 顶部 1pt 高光边。
private struct GooSurface: View {
    var rects: [CGRect]
    var blur: CGFloat
    var top: Color
    var bottom: Color
    var rim: Double

    var body: some View {
        ZStack {
            LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
                .mask { GooCanvas(rects: rects, blur: blur) }

            LinearGradient(colors: [.white.opacity(rim), .white.opacity(0)],
                           startPoint: .top, endPoint: .center)
                .mask {
                    ZStack {
                        GooCanvas(rects: rects, blur: blur)
                        GooCanvas(rects: rects, blur: blur)
                            .offset(y: 1.1)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
                }
        }
    }
}
