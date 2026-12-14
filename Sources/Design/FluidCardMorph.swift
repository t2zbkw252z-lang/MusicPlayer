import SwiftUI

// MARK: - 卡片流态形变（fluid-card-fullscreen-morph 适配）
// 参考实现是单 Canvas 全场景绘制（健康卡片 demo）；这里只提取其手写
// Spring 数学与形变时序参数，驱动 SwiftUI overlay 的封面 hero 形变：
// 歌单卡封面从卡片位置连续插值（位置/尺寸/圆角）到详情页头部，
// 详情内容按 sContent/sRows 两套弹簧淡入上浮，返回时反向。
// 弹簧参数与参考 Engine.step 逐项一致：
//   sPos     开 0.44/0.84 · 关 0.46/0.88
//   sW       开 0.46/0.80 · 关 0.44/0.82
//   sH       开 0.58/0.70 · 关 0.54/0.76
//   sContent 开 0.50/1.0  · 关 0.36/1.0
//   sRows    开 1.0/1.0   · 关 0.28/1.0

/// 手写弹簧积分器（参考 Spring 原样：k=(2π/response)²，4 子步半隐式欧拉）
struct FluidSpring {
    var x: Double = 0
    var v: Double = 0
    mutating func step(to target: Double, response: Double, damping: Double, dt: Double) {
        let k = pow(2 * Double.pi / response, 2)
        let c = 2 * damping * sqrt(k)
        let n = 4
        let h = dt / Double(n)
        for _ in 0..<n {
            let a = k * (target - x) - c * v
            v += a * h
            x += v * h
        }
    }
    var settled: Bool { abs(v) < 0.002 }
}

/// 形变引擎：五套弹簧同参考 Engine（去掉自动编排/拖拽/按压的 demo 逻辑，
/// 只保留开/关两态与逐帧步进；dt 钳制 1/30 同参考）。
final class FluidMorphEngine: ObservableObject {
    /// 必须 @Published：关闭时若无任何状态变更，HomeView 不重渲染，
    /// TimelineView 保持 paused，关闭动画永远不跑（详情关不掉）。
    @Published private(set) var target = 0.0
    var sPos = FluidSpring()
    var sW = FluidSpring()
    var sH = FluidSpring()
    var sContent = FluidSpring()
    var sRows = FluidSpring()
    private var last: Double? = nil

    var isOpen: Bool { target > 0.5 }
    /// 全部弹簧静止（可停 TimelineView 省电）
    var settled: Bool {
        [sPos, sW, sH, sContent, sRows].allSatisfy {
            abs($0.x - target) < 0.002 && $0.settled
        }
    }
    /// 关闭动画走完（可卸载详情层、恢复卡片封面）
    var closedAndSettled: Bool { target == 0 && sPos.x < 0.02 && settled }

    func open(reduceMotion: Bool) {
        target = 1
        last = nil
        if reduceMotion { snap(to: 1) }
    }

    func close(reduceMotion: Bool) {
        target = 0
        last = nil
        if reduceMotion { snap(to: 0) }
    }

    /// Reduce Motion：不形变，直接到位（外层只做淡入淡出）
    private func snap(to value: Double) {
        sPos.x = value; sW.x = value; sH.x = value
        sContent.x = value; sRows.x = value
        sPos.v = 0; sW.v = 0; sH.v = 0; sContent.v = 0; sRows.v = 0
    }

    func step(now: Double) {
        guard let prev = last else { last = now; return }
        let dt = min(max(now - prev, 0), 1.0 / 30.0)
        last = now
        guard dt > 0 else { return }
        let tg = target
        let opening = tg > 0.5
        sPos.step(to: tg, response: opening ? 0.44 : 0.46,
                  damping: opening ? 0.84 : 0.88, dt: dt)
        sW.step(to: tg, response: opening ? 0.46 : 0.44,
                damping: opening ? 0.80 : 0.82, dt: dt)
        sH.step(to: tg, response: opening ? 0.58 : 0.54,
                damping: opening ? 0.70 : 0.76, dt: dt)
        sContent.step(to: tg, response: opening ? 0.50 : 0.36, damping: 1, dt: dt)
        sRows.step(to: tg, response: tg > 0.5 ? 1.0 : 0.28, damping: 1, dt: dt)
    }
}

private func fluidLerp(_ a: CGFloat, _ b: CGFloat, _ t: Double) -> CGFloat {
    a + (b - a) * CGFloat(t)
}

/// 封面 hero 形变层：from/to 为 overlay 坐标系内的矩形，
/// 位置用 sPos、宽用 sW、高用 sH 分别插值（参考的流态错峰感），
/// 圆角随 sPos 从卡片圆角插值到详情头部圆角。
/// 性能：图片按固定基准尺寸渲染、只做 scaleEffect 变换，
/// 不逐帧改 frame 触发图片重布局/重缩放；形变期间不画阴影
/// （阴影是离屏渲染大户，落定后由详情真实封面阴影接管）；
/// 封面直接取内存缓存同步显示，不挂 .task。
struct FluidHeroArtwork: View {
    let artworkURL: URL?
    let from: CGRect
    let to: CGRect
    let fromCorner: CGFloat
    let toCorner: CGFloat
    let engine: FluidMorphEngine
    /// 形变完成且打开时隐藏（真实详情封面接管，避免双层）
    var hiddenWhenSettledOpen: Bool = true

    var body: some View {
        let frame = CGRect(
            x: fluidLerp(from.minX, to.minX, engine.sPos.x),
            y: fluidLerp(from.minY, to.minY, engine.sPos.x),
            width: max(1, fluidLerp(from.width, to.width, engine.sW.x)),
            height: max(1, fluidLerp(from.height, to.height, engine.sH.x))
        )
        // 基准尺寸取起终点较大者，逐帧只变 scale 不变布局
        let base = CGSize(width: max(from.width, to.width, 1),
                          height: max(from.height, to.height, 1))
        let scaleX = frame.width / base.width
        let scaleY = frame.height / base.height
        let corner = fluidLerp(fromCorner, toCorner, engine.sPos.x)
            / max(scaleX, 0.01)
        let settledOpen = hiddenWhenSettledOpen && engine.isOpen && engine.settled

        Group {
            if let artworkURL, let cached = ArtworkCache.cached(for: artworkURL) {
                Image(uiImage: cached).resizable().scaledToFill()
            } else if let artworkURL {
                CachedArtworkImage(url: artworkURL) { Theme.accentSoft }
            } else {
                ZStack {
                    Theme.accentSoft
                    VinylDisc(artworkURL: nil, size: base.width * 0.62)
                }
            }
        }
        .frame(width: base.width, height: base.height)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1 / max(scaleX, 0.01))
        )
        .scaleEffect(x: scaleX, y: scaleY)
        .position(x: frame.midX, y: frame.midY)
        .opacity(settledOpen ? 0 : 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
