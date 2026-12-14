import SwiftUI

// MARK: - Fathom Veil 底栏（扁平深蓝条 + 面纱抽屉）
// 规范：#20427F 94% 平填、白 12% 顶细线、无模糊无悬浮药丸无阴影；
// 20pt 线性图标 + 11pt Medium 标签，选中纯白、空闲白 58%。
// App 有 6 个 tab + 「+」快捷抽屉（功能保留）：抽屉是底栏上方展开的面纱面板。
// 旧 Metal 液态玻璃渲染已退役（GlassEngine/Renderer/Layout 文件保留为空壳，
// 因快照推送无法删文件）；接口与 RootView 的调用方式不变。

struct LiquidGlassTabBar: View {
    @Binding var selection: Int
    @Binding var drawerOpen: Bool
    let tabs: [(icon: String, title: String)]
    let tiles: [(icon: String, name: String)]
    var onTile: (Int) -> Void
    /// 右侧圆钮 = 搜索（长按打开快捷抽屉，抽屉动作也在设置页有一份）
    var searchSelected: Bool = false
    var onSearch: () -> Void = {}

    @State private var lastLongPress = Date.distantPast

    var body: some View {
        VStack(spacing: 0) {
            if drawerOpen {
                drawerPanel
                    .padding(.horizontal, FV.Space.cardMargin)
                    .padding(.bottom, FV.Space.gap)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            bar
        }
        .animation(FV.Motion.standard, value: drawerOpen)
        .animation(FV.Motion.chip, value: selection)
    }

    // MARK: 底栏本体

    private var bar: some View {
        HStack(spacing: 0) {
            ForEach(Array(tabs.enumerated()), id: \.offset) { index, tab in
                Button {
                    if selection != index { Haptics.soft() }
                    selection = index
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 20, weight: .medium))
                            .frame(height: 24)
                        Text(tab.title)
                            .font(FV.font(FV.TypeSize.tabLabel, .medium))
                    }
                    .foregroundStyle(index == selection ? FV.text : FV.tabIdle)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: FV.minTouch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityValue(index == selection ? "已选中" : "")
                .accessibilityAddTraits(index == selection ? AccessibilityTraits([.isButton, .isSelected]) : .isButton)
            }

            // 右侧圆钮：搜索。点按进搜索页，长按展开快捷抽屉
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(FV.text)
                .frame(width: FV.glassButtonSize, height: FV.glassButtonSize)
                .background(searchSelected || drawerOpen ? FV.veilChosen : FV.glassButton,
                            in: Circle())
                .overlay(Circle().strokeBorder(
                    searchSelected ? Color.white : FV.buttonOutline, lineWidth: 1))
                .frame(width: 52, height: FV.minTouch)
                .contentShape(Rectangle())
                .gesture(
                    TapGesture().onEnded {
                        // 长按刚触发过抽屉时，松手不连带进搜索
                        if Date().timeIntervalSince(lastLongPress) > 0.6 {
                            Haptics.soft()
                            onSearch()
                        }
                    }
                )
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                        lastLongPress = Date()
                        Haptics.soft()
                        drawerOpen.toggle()
                    }
                )
                .accessibilityLabel("搜索")
                .accessibilityHint("长按打开快捷动作")
                .accessibilityAddTraits(searchSelected ? AccessibilityTraits([.isButton, .isSelected]) : .isButton)
        }
        .padding(.horizontal, FV.Space.sm)
        .padding(.top, 11)
        .padding(.bottom, 2)
        .background {
            FV.tabBar.ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .top) {
            Rectangle().fill(FV.hairline).frame(height: 1)
        }
    }

    // MARK: 快捷抽屉（面纱面板，4 列瓦片）

    private var drawerPanel: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: FV.Space.gap), count: 4),
            spacing: FV.Space.gap
        ) {
            ForEach(Array(tiles.enumerated()), id: \.offset) { index, tile in
                Button {
                    drawerOpen = false
                    onTile(index)
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: tile.icon)
                            .font(.system(size: 20, weight: .medium))
                            .frame(height: 24)
                        Text(tile.name)
                            .font(FV.font(FV.TypeSize.tabLabel, .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundStyle(FV.text)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 56)
                    .veil(radius: FV.Radius.tile)
                    .contentShape(RoundedRectangle(cornerRadius: FV.Radius.tile, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tile.name)
            }
        }
        .padding(FV.Space.md)
        .background(
            RoundedRectangle(cornerRadius: FV.Radius.veil, style: .continuous)
                .fill(FV.groundFoot.opacity(0.78))
        )
        .veil(radius: FV.Radius.veil)
    }
}
