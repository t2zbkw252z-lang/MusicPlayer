import SwiftUI

// MARK: - 液态玻璃悬浮底栏（Metal 折射版）
// 适配自参考实现 liquid-glass-floating-tabbar：去掉自动演示/手机框/假 feed，
// 只保留底栏区域的折射玻璃 + 放大透镜拖拽 + "+" 形变抽屉，驱动真实 tab 与快捷动作。
// 弹簧积分器与 k/c 常数、折射/色散/高光参数与参考逐项一致；配色换黑胶 token（雾灰/树莓红，浅深两套）。
// 玻璃折射的是底栏区域的程序化背景纹理（画布渐变+树莓光晕），不抓取实时内容，滚动不掉帧。

// MARK: - Spring（参考原样）

struct GlassSpring {
    var x: Double
    var v: Double = 0
    var target: Double
    var k: Double
    var c: Double
    init(_ x: Double, k: Double, c: Double) {
        self.x = x; self.target = x; self.k = k; self.c = c
    }
    mutating func step(_ dt: Double) {
        let a = -k * (x - target) - c * v
        v += a * dt
        x += v * dt
    }
    var settled: Bool { abs(x - target) < 0.0015 && abs(v) < 0.02 }
}

func clamp01(_ v: Double) -> Double { min(1, max(0, v)) }
func smooth(_ v: Double) -> Double { let t = clamp01(v); return t * t * (3 - 2 * t) }

// MARK: - Layout

struct GlassLayout {
    /// 参考宽度 393pt（标准款 iPhone）；全部尺寸按 s = 实际宽 / 参考宽 等比缩放
    static let referenceWidth: CGFloat = 393
    /// 参考宽度下底栏总高：抽屉展开高 128（14 + 56×2 + 2）+ 底部边距 15。
    /// 高度与宽度成正比，视图以 aspectRatio(referenceWidth / referenceHeight)
    /// 由实际布局宽度派生高度，不读 UIScreen，任何机型/安全区都严丝合缝。
    static let referenceHeight: CGFloat = 143

    let size: CGSize
    let s: CGFloat
    let bar: CGRect
    let plusC: CGPoint
    let plusR: CGFloat
    let tabPad: CGFloat
    let tabW: CGFloat
    let tabCount: Int
    let panelH: CGFloat
    let rowH: CGFloat
    let panelTopPad: CGFloat

    init(_ size: CGSize, tabCount: Int) {
        self.size = size
        self.tabCount = tabCount
        let s = min(size.width / Self.referenceWidth, 1.15)
        self.s = s
        let m: CGFloat = 15 * s
        let bh: CGFloat = 54 * s
        plusR = bh / 2
        plusC = CGPoint(x: size.width - m - bh / 2, y: size.height - m - bh / 2)
        let barX0 = m
        let barX1 = plusC.x - plusR - 9 * s
        bar = CGRect(x: barX0, y: size.height - m - bh, width: barX1 - barX0, height: bh)
        tabPad = 5 * s
        tabW = (bar.width - 2 * tabPad) / CGFloat(tabCount)
        rowH = 56 * s
        panelTopPad = 14 * s
        panelH = panelTopPad + rowH * 2 + 2 * s
    }

    func tabCenter(_ i: Double) -> CGPoint {
        CGPoint(x: bar.minX + tabPad + tabW * (CGFloat(i) + 0.5), y: bar.midY)
    }
    func tabIndex(x: CGFloat) -> Double {
        Double((x - bar.minX - tabPad) / tabW - 0.5)
    }
    var panelFull: CGRect {
        CGRect(x: bar.minX, y: bar.maxY - panelH, width: bar.width, height: panelH)
    }
    func tileCenter(_ i: Int) -> CGPoint {
        let col = i % 4, row = i / 4
        let padX: CGFloat = 7 * s
        let colW = (bar.width - 2 * padX) / 4
        let p = panelFull
        return CGPoint(x: p.minX + padX + colW * (CGFloat(col) + 0.5),
                       y: p.minY + panelTopPad + rowH * CGFloat(row) + 17 * s)
    }
}
