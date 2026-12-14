import SwiftUI
import MetalKit
import UIKit

// MARK: - 液态玻璃悬浮底栏（Metal 折射版）
// 适配自参考实现 liquid-glass-floating-tabbar：去掉自动演示/手机框/假 feed，
// 只保留底栏区域的折射玻璃 + 放大透镜拖拽 + "+" 形变抽屉，驱动真实 tab 与快捷动作。
// 弹簧积分器与 k/c 常数、折射/色散/高光参数与参考逐项一致；配色换黑胶 token（雾灰/树莓红，浅深两套）。
// 玻璃折射的是底栏区域的程序化背景纹理（画布渐变+树莓光晕），不抓取实时内容，滚动不掉帧。

// MARK: - SwiftUI 底栏

struct LiquidGlassTabBar: View {
    @Binding var selection: Int
    @Binding var drawerOpen: Bool
    let tabs: [(icon: String, title: String)]
    let tiles: [(icon: String, name: String)]
    var onTile: (Int) -> Void
    /// 右下圆钮点按进搜索（长按展开快捷动作抽屉）
    var onSearch: () -> Void = {}

    @Environment(\.colorScheme) private var colorScheme
    @State private var engine = GlassEngine()
    @State private var renderer: GlassRenderer?
    @State private var isDown = false

    var body: some View {
        GeometryReader { geo in
            let L = GlassLayout(geo.size, tabCount: tabs.count)
            ZStack {
                GlassMetalView(engine: engine, tabs: tabs, tiles: tiles,
                               dark: colorScheme == .dark) { r in
                    renderer = r
                }
                Color.clear
                    .contentShape(hitPath(L))
                    .gesture(
                        DragGesture(minimumDistance: 0, coordinateSpace: .local)
                            .onChanged { v in
                                renderer?.wake()
                                if !isDown {
                                    isDown = true
                                    engine.down(v.location, L)
                                } else {
                                    engine.move(v.location, L)
                                }
                            }
                            .onEnded { _ in
                                isDown = false
                                engine.up()
                                renderer?.wake()
                            }
                    )
            }
        }
        // 高度由实际布局宽度按参考比例派生（143/393），与内部 GlassLayout 同源，
        // 不读 UIScreen：SE 到 Pro Max、任何安全区下都严丝合缝。
        .aspectRatio(GlassLayout.referenceWidth / GlassLayout.referenceHeight,
                     contentMode: .fit)
        .onAppear {
            engine.tabCount = tabs.count
            engine.tileCount = tiles.count
            engine.onSelect = { i in
                if selection != i { selection = i }
            }
            engine.onTile = { i in onTile(i) }
            engine.onSearchTap = { onSearch() }
            engine.onOpenChange = { o in
                if drawerOpen != o { drawerOpen = o }
            }
            engine.select(selection, notify: false)
            engine.sel.x = Double(selection)
        }
        .onChange(of: selection) { _, new in
            if engine.selected != new {
                engine.select(new, notify: false)
                renderer?.wake()
            }
        }
        .onChange(of: drawerOpen) { _, new in
            if engine.isOpen != new {
                engine.setOpen(new)
                renderer?.wake()
            }
        }
        // 玻璃底栏是 Metal 画布，VoiceOver 看不见：给它一套等价的按钮树
        .accessibilityRepresentation {
            HStack {
                ForEach(Array(tabs.enumerated()), id: \.offset) { index, tab in
                    Button(tab.title) { selection = index }
                        .accessibilityValue(index == selection ? "已选中" : "")
                }
                Button("搜索") { onSearch() }
                    .accessibilityHint("长按打开快捷动作")
                Button(drawerOpen ? "关闭快捷动作" : "快捷动作") {
                    drawerOpen.toggle()
                }
                if drawerOpen {
                    ForEach(Array(tiles.enumerated()), id: \.offset) { index, tile in
                        Button(tile.name) {
                            drawerOpen = false
                            onTile(index)
                        }
                    }
                }
            }
        }
    }

    private func hitPath(_ L: GlassLayout) -> Path {
        var p = Path()
        if drawerOpen {
            p.addRoundedRect(in: L.panelFull, cornerSize: CGSize(width: 28, height: 28))
        } else {
            p.addRoundedRect(in: L.bar.insetBy(dx: -8, dy: -12),
                             cornerSize: CGSize(width: 30, height: 30))
        }
        p.addEllipse(in: CGRect(x: L.plusC.x - L.plusR - 10, y: L.plusC.y - L.plusR - 10,
                                width: (L.plusR + 10) * 2, height: (L.plusR + 10) * 2))
        return p
    }
}

struct GlassMetalView: UIViewRepresentable {
    let engine: GlassEngine
    let tabs: [(icon: String, title: String)]
    let tiles: [(icon: String, name: String)]
    let dark: Bool
    var onRenderer: (GlassRenderer) -> Void

    func makeCoordinator() -> GlassRenderer {
        let r = GlassRenderer(engine: engine, tabs: tabs, tiles: tiles, dark: dark)
        DispatchQueue.main.async { onRenderer(r) }
        return r
    }

    func makeUIView(context: Context) -> MTKView {
        let v = MTKView(frame: .zero, device: context.coordinator.device)
        v.colorPixelFormat = .bgra8Unorm
        v.framebufferOnly = true
        v.preferredFramesPerSecond = 60
        v.isPaused = false
        v.enableSetNeedsDisplay = false
        v.isOpaque = false
        v.backgroundColor = .clear
        v.layer.isOpaque = false
        v.isUserInteractionEnabled = false
        v.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        v.delegate = context.coordinator
        context.coordinator.view = v
        return v
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        if context.coordinator.dark != dark {
            context.coordinator.dark = dark
            context.coordinator.invalidateTextures()
            context.coordinator.wake()
        }
    }
}
