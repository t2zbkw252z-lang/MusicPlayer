import SwiftUI

// MARK: - Engine（弹簧常数与参考一致）

final class GlassEngine {
    var sel = GlassSpring(0, k: 230, c: 22)
    var lift = GlassSpring(0, k: 340, c: 27)
    var open = GlassSpring(0, k: 150, c: 15)
    var plusPress = GlassSpring(0, k: 520, c: 30)
    var tilePress: [GlassSpring] = (0..<8).map { _ in GlassSpring(0, k: 420, c: 30) }

    var selected = 0
    var isOpen = false
    var tabCount = 5
    var tileCount = 8

    var onSelect: ((Int) -> Void)?
    var onTile: ((Int) -> Void)?
    var onOpenChange: ((Bool) -> Void)?

    enum Mode { case none, bar, plus, tile(Int) }
    var touching = false
    var mode: Mode = .none
    var last: Double? = nil

    var settled: Bool {
        !touching && sel.settled && lift.settled && open.settled
            && plusPress.settled && tilePress.allSatisfy { $0.settled }
    }

    func select(_ i: Int, notify: Bool = true) {
        let clamped = min(tabCount - 1, max(0, i))
        selected = clamped
        sel.target = Double(clamped)
        if notify { onSelect?(clamped) }
    }

    func setOpen(_ o: Bool) {
        guard isOpen != o else { return }
        isOpen = o
        open.target = o ? 1 : 0
        open.c = o ? 14.5 : 19
        onOpenChange?(o)
    }

    func update(_ now: Double) {
        guard let l = last else { last = now; return }
        var dt = now - l
        last = now
        if dt <= 0 { return }
        dt = min(dt, 0.1)
        let n = max(1, Int((dt * 240).rounded(.up)))
        let h = dt / Double(n)
        for _ in 0..<n {
            sel.step(h); lift.step(h); open.step(h); plusPress.step(h)
            for i in 0..<tilePress.count { tilePress[i].step(h) }
        }
    }

    func down(_ p: CGPoint, _ L: GlassLayout) {
        touching = true
        let dx = p.x - L.plusC.x, dy = p.y - L.plusC.y
        if dx * dx + dy * dy < (L.plusR + 10 * L.s) * (L.plusR + 10 * L.s) {
            mode = .plus
            plusPress.target = 1
            return
        }
        if isOpen {
            if L.panelFull.contains(p) {
                var best = -1
                var bd: CGFloat = 34 * L.s
                for i in 0..<tileCount {
                    let c = L.tileCenter(i)
                    let d = hypot(p.x - c.x, p.y - (c.y + 6 * L.s))
                    if d < bd { bd = d; best = i }
                }
                if best >= 0 {
                    mode = .tile(best)
                    tilePress[best].target = 1
                } else { mode = .none }
            } else { mode = .none }
            return
        }
        if L.bar.insetBy(dx: -8 * L.s, dy: -12 * L.s).contains(p) {
            mode = .bar
            lift.target = 1
            sel.k = 420; sel.c = 30
            sel.target = min(Double(tabCount - 1), max(0, L.tabIndex(x: p.x)))
        } else {
            mode = .none
        }
    }

    func move(_ p: CGPoint, _ L: GlassLayout) {
        if case .bar = mode {
            sel.target = min(Double(tabCount - 1) + 0.12, max(-0.12, L.tabIndex(x: p.x)))
        }
    }

    func up() {
        touching = false
        switch mode {
        case .bar:
            lift.target = 0
            sel.k = 230; sel.c = 22
            select(min(tabCount - 1, max(0, Int(sel.target.rounded()))))
        case .plus:
            plusPress.target = 0
            setOpen(!isOpen)
        case .tile(let i):
            tilePress[i].target = 0
            setOpen(false)
            onTile?(i)
        case .none:
            break
        }
        mode = .none
    }
}
