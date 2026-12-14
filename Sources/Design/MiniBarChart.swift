import SwiftUI

// MARK: - 微型柱状图交互切换（参考 stringers.io interactive-mini-bar-chart-morph）
// 保留参考弹簧/时序：ui 0.46/0.8、bar 0.58/0.64、stagger 0.042。
// 数据由统计页传入真实听歌记录（按日 × 来源秒数分桶），不造假数据。

struct MiniBarSegment {
    let name: String
    let seconds: Double
}

struct MiniBar {
    let axisLabel: String
    let segments: [MiniBarSegment]

    var total: Double { segments.reduce(0) { $0 + $1.seconds } }
}

struct MiniBarRange {
    let key: String
    let caption: String
    let bars: [MiniBar]

    var total: Double { bars.reduce(0) { $0 + $1.total } }
    var maxBar: Double { max(bars.map { $0.total }.max() ?? 0, 1) }
}

private enum MiniBarMotion {
    static let ui = Animation.spring(response: 0.46, dampingFraction: 0.8)
    static let bar = Animation.spring(response: 0.58, dampingFraction: 0.64)
    static let stagger: Double = 0.042
}

/// 来源配色：玫红打头，极光色系跟随；深浅模式都可读
private enum MiniBarPalette {
    static func gradient(for source: String) -> LinearGradient {
        let pair: (Color, Color)
        switch source {
        case "网易云":
            pair = (Color(light: 0xF9577E, dark: 0xFF8FA6), Theme.accent)
        case "QQ 音乐":
            pair = (Color(light: 0x3DD6A3, dark: 0x5FE3BC), Color(light: 0x0FAE7C, dark: 0x17C793))
        case "酷狗":
            pair = (Color(light: 0x6EA8FF, dark: 0x8FBBFF), Color(light: 0x2F6BE0, dark: 0x4C7DFF))
        case "本地":
            pair = (Color(light: 0xA584FF, dark: 0xBFA3FF), Color(light: 0x7A4DF0, dark: 0x8F66F5))
        default:
            pair = (Color(light: 0xF5B26B, dark: 0xFFC98A), Color(light: 0xE07B2F, dark: 0xF08C3C))
        }
        return LinearGradient(colors: [pair.0, pair.1],
                              startPoint: .top, endPoint: .bottom)
    }
}

struct MiniBarChart: View {
    let ranges: [MiniBarRange]

    @State private var rangeIndex = 0
    @State private var selected = 0
    @State private var hapticTick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var data: MiniBarRange {
        ranges[min(rangeIndex, max(ranges.count - 1, 0))]
    }

    private var selectedBar: MiniBar? {
        guard data.bars.indices.contains(selected) else { return nil }
        return data.bars[selected]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            titleRow
            metricRow
                .padding(.top, 10)
            chart
                .frame(height: 190)
                .padding(.top, 4)
            legendRow
                .padding(.top, 12)
        }
        .sensoryFeedback(.selection, trigger: hapticTick)
        .onAppear { selected = peakIndex }
    }

    // MARK: 标题与指标

    private var titleRow: some View {
        HStack(spacing: 8) {
            glyph
            Text("聆听时长")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 8)
            MiniBarRangePicker(
                keys: ranges.map { $0.key },
                index: rangeIndex,
                reduceMotion: reduceMotion,
                onPick: pickRange
            )
        }
        .frame(height: 32)
    }

    private var glyph: some View {
        HStack(alignment: .bottom, spacing: 2) {
            glyphBar("网易云", 7)
            glyphBar("酷狗", 12)
            glyphBar("本地", 9)
            glyphBar("QQ 音乐", 14)
        }
        .frame(width: 26, height: 26)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.accentSoft.opacity(0.55))
        )
        .accessibilityHidden(true)
    }

    private func glyphBar(_ source: String, _ height: CGFloat) -> some View {
        Capsule()
            .fill(MiniBarPalette.gradient(for: source))
            .frame(width: 3, height: height)
    }

    private var metricRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(Self.durationText(data.total))
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(.numericText(value: data.total))
            Spacer(minLength: 4)
            Text(data.caption)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.ink2)
        }
        .frame(height: 42)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(data.caption)共听 \(Self.durationText(data.total))")
    }

    // MARK: 图表

    private var chart: some View {
        GeometryReader { geo in
            chartContent(size: geo.size)
        }
    }

    private func chartContent(size: CGSize) -> some View {
        let count = max(data.bars.count, 1)
        let slot = size.width / CGFloat(count)
        let bubbleZone: CGFloat = 38
        let axisZone: CGFloat = 22
        let plotH = max(40, size.height - bubbleZone - axisZone)
        return ZStack(alignment: .topLeading) {
            gridLines(plotH: plotH, bubbleZone: bubbleZone)
            barsRow(slot: slot, plotH: plotH)
                .offset(y: bubbleZone)
            axisRow(slot: slot)
                .offset(y: bubbleZone + plotH + 8)
            if let bar = selectedBar, bar.total > 0 {
                bubble(bar: bar, slot: slot, plotH: plotH, bubbleZone: bubbleZone)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .contentShape(Rectangle())
        .gesture(scrubGesture(slot: slot, count: count))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(chartAccessibilityLabel)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: scrub(min(data.bars.count - 1, selected + 1))
            case .decrement: scrub(max(0, selected - 1))
            @unknown default: break
            }
        }
    }

    private var chartAccessibilityLabel: String {
        guard let bar = selectedBar else { return "聆听时长柱状图" }
        return "聆听时长柱状图，\(bar.axisLabel) \(Self.durationText(bar.total))"
    }

    private func gridLines(plotH: CGFloat, bubbleZone: CGFloat) -> some View {
        VStack(spacing: 0) {
            dashedLine
            Spacer(minLength: 0)
            dashedLine
            Spacer(minLength: 0)
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
        }
        .frame(height: plotH + 3)
        .offset(y: bubbleZone)
    }

    private var dashedLine: some View {
        MiniBarHLine()
            .stroke(Theme.hairline,
                    style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [2, 5]))
            .frame(height: 1)
    }

    private func barHeight(_ index: Int, plotH: CGFloat) -> CGFloat {
        guard data.bars.indices.contains(index) else { return 0 }
        let ratio = data.bars[index].total / data.maxBar
        // 有记录的柱子至少留一小截可见高度，零记录保持为零（不造柱）
        return ratio > 0 ? max(6, CGFloat(ratio) * plotH) : 0
    }

    private func barsRow(slot: CGFloat, plotH: CGFloat) -> some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(data.bars.indices, id: \.self) { index in
                barCell(index, slot: slot, plotH: plotH)
            }
        }
        .frame(height: plotH, alignment: .bottom)
    }

    private func barCell(_ index: Int, slot: CGFloat, plotH: CGFloat) -> some View {
        let isOn = index == selected
        return MiniStackedBar(
            segments: data.bars[index].segments,
            height: barHeight(index, plotH: plotH),
            width: min(30, slot * 0.6)
        )
        .opacity(isOn ? 1.0 : 0.42)
        .scaleEffect(x: isOn ? 1.08 : 1.0, y: 1.0, anchor: .bottom)
        .frame(width: slot, height: plotH, alignment: .bottom)
        .animation(barAnimation(index), value: rangeIndex)
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : MiniBarMotion.ui,
                   value: selected)
    }

    private func barAnimation(_ index: Int) -> Animation {
        reduceMotion
            ? .easeInOut(duration: 0.2)
            : MiniBarMotion.bar.delay(Double(index) * MiniBarMotion.stagger)
    }

    private func axisRow(slot: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(data.bars.indices, id: \.self) { index in
                axisLabel(index)
                    .frame(width: slot)
            }
        }
    }

    private func axisLabel(_ index: Int) -> some View {
        let isOn = index == selected
        return Text(data.bars[index].axisLabel)
            .font(.system(size: 11, weight: isOn ? .bold : .medium, design: .rounded))
            .foregroundStyle(isOn ? Theme.ink : Theme.ink2.opacity(0.85))
            .contentTransition(.opacity)
            .lineLimit(1)
            .fixedSize()
    }

    private func bubble(bar: MiniBar, slot: CGFloat,
                        plotH: CGFloat, bubbleZone: CGFloat) -> some View {
        let x = slot * (CGFloat(selected) + 0.5)
        let top = bubbleZone + plotH - barHeight(selected, plotH: plotH)
        return MiniBarBubble(text: Self.durationText(bar.total))
            .position(x: x, y: top - 22)
            .animation(barAnimation(selected), value: rangeIndex)
            .allowsHitTesting(false)
    }

    private func scrubGesture(slot: CGFloat, count: Int) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let raw = Int((value.location.x / max(slot, 1)).rounded(.down))
                scrub(min(count - 1, max(0, raw)))
            }
    }

    // MARK: 图例（选中柱的来源构成）

    private var legendRow: some View {
        HStack(spacing: 0) {
            if let bar = selectedBar, bar.total > 0 {
                ForEach(Array(bar.segments.enumerated()), id: \.offset) { index, segment in
                    legendItem(segment, total: bar.total)
                    if index < bar.segments.count - 1 { Spacer(minLength: 4) }
                }
            } else {
                Text("这一段没有记录")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.ink2)
            }
        }
        .frame(height: 14)
    }

    private func legendItem(_ segment: MiniBarSegment, total: Double) -> some View {
        let pct = Int((segment.seconds / max(total, 1) * 100).rounded())
        return HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(MiniBarPalette.gradient(for: segment.name))
                .frame(width: 8, height: 8)
            Text(segment.name)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.ink2)
            Text("\(pct)%")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .contentTransition(.numericText(value: Double(pct)))
        }
        .fixedSize()
    }

    // MARK: 交互

    private var peakIndex: Int {
        data.bars.indices.max { data.bars[$0].total < data.bars[$1].total } ?? 0
    }

    private func pickRange(_ index: Int) {
        guard index != rangeIndex, ranges.indices.contains(index) else { return }
        hapticTick += 1
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : MiniBarMotion.ui) {
            rangeIndex = index
            selected = peakIndexFor(index)
        }
    }

    private func peakIndexFor(_ range: Int) -> Int {
        let bars = ranges[range].bars
        return bars.indices.max { bars[$0].total < bars[$1].total } ?? 0
    }

    private func scrub(_ index: Int) {
        guard index != selected, data.bars.indices.contains(index) else { return }
        hapticTick += 1
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : MiniBarMotion.ui) {
            selected = index
        }
    }

    static func durationText(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        if total >= 3600 {
            return String(format: "%.1f 小时", Double(total) / 3600)
        }
        if total >= 60 {
            return "\(total / 60) 分钟"
        }
        return "\(total) 秒"
    }
}

// MARK: - 范围选择（7天 / 30天 / 90天）

private struct MiniBarRangePicker: View {
    let keys: [String]
    let index: Int
    let reduceMotion: Bool
    let onPick: (Int) -> Void

    @Namespace private var thumbSpace

    var body: some View {
        HStack(spacing: 0) {
            ForEach(keys.indices, id: \.self) { i in
                item(i)
            }
        }
        .padding(3)
        .background(Capsule().fill(Theme.accentSoft.opacity(0.55)))
    }

    private func item(_ i: Int) -> some View {
        let isOn = i == index
        return Button {
            onPick(i)
        } label: {
            Text(keys[i])
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(isOn ? Color.white : Theme.ink2)
                .frame(width: 46, height: 26)
                .background(thumb(isOn))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("最近\(keys[i])")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    @ViewBuilder
    private func thumb(_ isOn: Bool) -> some View {
        if isOn {
            Capsule()
                .fill(Theme.vinyl)
                .shadow(color: Color.black.opacity(0.18), radius: 4, x: 0, y: 2)
                .matchedGeometryEffect(id: "thumb", in: thumbSpace)
                .animation(reduceMotion ? .easeInOut(duration: 0.2) : MiniBarMotion.ui,
                           value: index)
        }
    }
}

// MARK: - 堆叠柱

private struct MiniStackedBar: View {
    let segments: [MiniBarSegment]
    let height: CGFloat
    let width: CGFloat

    private let gap: CGFloat = 2

    var body: some View {
        // 底 → 顶：大来源在底，小来源在顶
        let ordered = segments.sorted { $0.seconds > $1.seconds }
        VStack(spacing: gap) {
            ForEach(Array(ordered.reversed().enumerated()), id: \.offset) { _, segment in
                segmentView(segment, count: ordered.count)
            }
        }
        .frame(width: width, height: height, alignment: .bottom)
        .clipShape(RoundedRectangle(cornerRadius: width * 0.32, style: .continuous))
    }

    private func segmentView(_ segment: MiniBarSegment, count: Int) -> some View {
        let total = max(segments.reduce(0) { $0 + $1.seconds }, 1)
        let usable = max(0, height - gap * CGFloat(max(count - 1, 0)))
        let h = max(0, usable * CGFloat(segment.seconds / total))
        return RoundedRectangle(cornerRadius: 2.5, style: .continuous)
            .fill(MiniBarPalette.gradient(for: segment.name))
            .frame(height: h)
    }
}

// MARK: - 数值气泡

private struct MiniBarBubble: View {
    let text: String

    var body: some View {
        VStack(spacing: -1) {
            Text(text)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color.white)
                .contentTransition(.numericText())
                .padding(.horizontal, 9)
                .frame(height: 25)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Theme.vinyl)
                )
            MiniBarBubbleTail()
                .fill(Theme.vinyl)
                .frame(width: 11, height: 5)
        }
        .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 5)
    }
}

private struct MiniBarBubbleTail: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.minY),
            control: CGPoint(x: rect.midX, y: rect.maxY * 2)
        )
        p.closeSubpath()
        return p
    }
}

private struct MiniBarHLine: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}
