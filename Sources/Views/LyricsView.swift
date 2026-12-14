import SwiftUI

/// 滚动歌词：当前行高亮居中、自动跟随、点行跳转；
/// 手动滑动后暂停跟随 4 秒（或点「回到当前」立即恢复）。
struct LyricsView: View {
    let lines: [LyricLine]
    let currentTime: Double
    /// 氛围背景沉浸模式下用白色文字
    var immersive: Bool = false
    var onSeek: (Double) -> Void

    @State private var lastManualScroll: Date?
    @State private var followSuspended = false

    @ScaledMetric(relativeTo: .title3) private var currentSize: CGFloat = 20
    @ScaledMetric(relativeTo: .body) private var lineSize: CGFloat = 16
    @ScaledMetric(relativeTo: .footnote) private var translationSize: CGFloat = 13
    @ScaledMetric(relativeTo: .footnote) private var resumeSize: CGFloat = 13

    private var currentIndex: Int {
        var index = 0
        for (i, line) in lines.enumerated() {
            if line.time <= currentTime + 0.2 { index = i } else { break }
        }
        return index
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 18) {
                        // 头尾留白，让第一行/最后一行也能滚到正中
                        Color.clear.frame(height: 90)
                        ForEach(lines) { line in
                            lineView(line)
                                .id(line.id)
                        }
                        Color.clear.frame(height: 90)
                    }
                    .padding(.horizontal, 34)
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 6)
                        .onChanged { _ in
                            lastManualScroll = Date()
                            if !followSuspended { followSuspended = true }
                        }
                )
                .onAppear {
                    proxy.scrollTo(currentIndex, anchor: .center)
                }
                .onChange(of: currentIndex) { _, index in
                    if let last = lastManualScroll,
                       Date().timeIntervalSince(last) < 4 {
                        return // 用户在看别处，先不抢
                    }
                    followSuspended = false
                    withAnimation(FV.Motion.enter) {
                        proxy.scrollTo(index, anchor: .center)
                    }
                }
                .onChange(of: followSuspended) { _, suspended in
                    if !suspended {
                        withAnimation(FV.Motion.enter) {
                            proxy.scrollTo(currentIndex, anchor: .center)
                        }
                    }
                }
            }
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.14),
                        .init(color: .black, location: 0.86),
                        .init(color: .clear, location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            if followSuspended {
                Button {
                    lastManualScroll = nil
                    followSuspended = false
                } label: {
                    Label("回到当前", systemImage: "location.fill")
                        .font(FV.font(resumeSize, .medium))
                        .foregroundStyle(FV.text)
                        .padding(.horizontal, 16)
                        .frame(height: FV.chipHeight)
                        .frame(minHeight: FV.minTouch)
                        .background(FV.groundFoot.opacity(0.78), in: Capsule())
                        .overlay(Capsule().strokeBorder(FV.chipOutline, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .padding(.bottom, 6)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(FV.Motion.standard, value: followSuspended)
    }

    private func lineView(_ line: LyricLine) -> some View {
        let isCurrent = line.id == currentIndex
        let distance = abs(line.id - currentIndex)
        return Button {
            lastManualScroll = nil
            followSuspended = false
            onSeek(line.time)
        } label: {
            VStack(spacing: 4) {
                Text(line.text)
                    .font(FV.font(isCurrent ? currentSize : lineSize, .medium))
                    .foregroundStyle(textColor(isCurrent: isCurrent, distance: distance))
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                if let translation = line.translation {
                    Text(translation)
                        .font(FV.font(translationSize))
                        .foregroundStyle(translationColor(isCurrent: isCurrent))
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: Theme.minTouch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(line.translation.map { "\(line.text)，\($0)" } ?? line.text)
        .accessibilityValue(isCurrent ? "正在唱" : "")
        .accessibilityHint("点按跳到这一句")
        .animation(FV.Motion.quick, value: currentIndex)
    }

    private func textColor(isCurrent: Bool, distance: Int) -> Color {
        if isCurrent { return FV.text }
        switch distance {
        case 1: return FV.text.opacity(0.76)
        case 2: return FV.text.opacity(0.55)
        default: return FV.text.opacity(0.38)
        }
    }

    private func translationColor(isCurrent: Bool) -> Color {
        FV.text.opacity(isCurrent ? 0.76 : 0.45)
    }
}

/// 无歌词 / 加载中占位（与唱片舞台同高，切换不跳）
struct LyricsPlaceholder: View {
    var loading: Bool
    var immersive: Bool = false

    @ScaledMetric(relativeTo: .subheadline) private var textSize: CGFloat = 14

    var body: some View {
        VStack(spacing: 12) {
            if loading {
                ProgressView()
                    .tint(FV.text)
                Text("找歌词中…")
                    .font(FV.font(textSize))
                    .foregroundStyle(FV.textSecondary)
            } else {
                Image(systemName: "text.quote")
                    .font(.system(size: 30, weight: .regular))
                    .foregroundStyle(FV.textLabel)
                    .accessibilityHidden(true)
                Text("暂无歌词")
                    .font(FV.font(textSize))
                    .foregroundStyle(FV.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
