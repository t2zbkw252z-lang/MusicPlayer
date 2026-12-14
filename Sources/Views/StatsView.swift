import SwiftUI

struct StatsView: View {
    @ObservedObject private var stats = ListeningStats.shared

    @ScaledMetric(relativeTo: .largeTitle) private var heroNumberSize: CGFloat = 44
    @ScaledMetric(relativeTo: .headline) private var heroUnitSize: CGFloat = 17
    @ScaledMetric(relativeTo: .title3) private var cardValueSize: CGFloat = 21
    @ScaledMetric(relativeTo: .subheadline) private var rowTitleSize: CGFloat = 14.5
    @ScaledMetric(relativeTo: .footnote) private var rankSize: CGFloat = 14
    @ScaledMetric(relativeTo: .caption) private var captionSize: CGFloat = 12.5
    @ScaledMetric(relativeTo: .caption) private var metaSize: CGFloat = 12

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "统计", subtitle: "你和唱片相处的时间")

            ScrollView {
                VStack(spacing: 14) {
                    heroCard

                    HStack(spacing: 14) {
                        smallCard(
                            title: "今天",
                            value: durationText(stats.todaySeconds),
                            icon: "sun.max.fill"
                        )
                        smallCard(
                            title: "播放次数",
                            value: "\(stats.totalPlays) 次",
                            icon: "play.circle.fill"
                        )
                    }

                    chartCard

                    if stats.topTracks.isEmpty {
                        GlassCard {
                            EmptyStateView(
                                title: "还没有记录",
                                message: "放几首歌，这里会长出\n你的听歌足迹"
                            )
                        }
                    } else {
                        topTracksCard
                        if !stats.topArtists.isEmpty {
                            topArtistsCard
                        }
                    }
                }
                .padding(.horizontal, Theme.pagePadding)
                .padding(.bottom, 16)
            }
        }
    }

    private var heroCard: some View {
        GlassCard(padding: 20) {
            HStack(spacing: 18) {
                VinylDisc(artworkURL: nil, size: 84)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    SectionTitle(text: "累计聆听")
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(bigNumber)
                            .font(.system(size: heroNumberSize, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(bigUnit)
                            .font(.system(size: heroUnitSize, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                    }
                    Text("共 \(stats.entries.count) 首歌被你放过")
                        .font(.system(size: captionSize))
                        .foregroundStyle(Theme.ink2)
                }
                Spacer()
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// 聆听时长柱状图：按日 × 来源真实记录分桶（7/30/90 天各 7 柱）。
    /// 记录从 2.4.7 起累积（今日已听种子导入），过去空白就是空白，不造柱。
    private var chartCard: some View {
        GlassCard(padding: 18) {
            if chartRanges.allSatisfy({ $0.total <= 0 }) {
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(text: "聆听时长")
                    Text("还没有按日记录，放几首歌，这里会长出柱状图")
                        .font(.system(size: captionSize))
                        .foregroundStyle(Theme.ink2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                MiniBarChart(ranges: chartRanges)
            }
        }
    }

    private var chartRanges: [MiniBarRange] {
        [
            makeRange(key: "7天", caption: "最近 7 天", days: 7),
            makeRange(key: "30天", caption: "最近 30 天", days: 30),
            makeRange(key: "90天", caption: "最近 90 天", days: 90),
        ]
    }

    /// 把最近 days 天等分 7 桶，每桶按来源汇总秒数
    private func makeRange(key: String, caption: String, days: Int) -> MiniBarRange {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let bucketCount = 7
        var bars: [MiniBar] = []
        for bucket in 0..<bucketCount {
            let startOffset = days - (bucket + 1) * days / bucketCount
            let endOffset = days - bucket * days / bucketCount
            var bySource: [String: Double] = [:]
            var firstDay = today
            for offset in startOffset..<endOffset {
                guard let day = calendar.date(byAdding: .day, value: -offset, to: today)
                else { continue }
                if offset == endOffset - 1 { firstDay = day }
                let dayKey = ListeningStats.dayKey(day)
                for (source, seconds) in stats.dailySeconds[dayKey] ?? [:] {
                    bySource[source, default: 0] += seconds
                }
            }
            let label = days <= 7
                ? weekdayLabel(firstDay)
                : monthDayLabel(firstDay)
            bars.append(MiniBar(
                axisLabel: label,
                segments: bySource
                    .map { MiniBarSegment(name: $0.key, seconds: $0.value) }
                    .sorted { $0.seconds > $1.seconds }
            ))
        }
        return MiniBarRange(key: key, caption: caption, bars: bars)
    }

    private func weekdayLabel(_ date: Date) -> String {
        let symbols = ["日", "一", "二", "三", "四", "五", "六"]
        let weekday = Calendar.current.component(.weekday, from: date)
        return symbols[max(0, min(6, weekday - 1))]
    }

    private func monthDayLabel(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M/d"
        return f.string(from: date)
    }

    private func smallCard(title: String, value: String, icon: String) -> some View {
        GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)
                Text(value)
                    .font(.system(size: cardValueSize, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(title)
                    .font(.system(size: metaSize))
                    .foregroundStyle(Theme.ink2)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var topTracksCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(text: "最常听的歌")
                let maxSeconds = stats.topTracks.first?.seconds ?? 1
                ForEach(Array(stats.topTracks.enumerated()), id: \.offset) { index, entry in
                    VStack(spacing: 6) {
                        HStack(spacing: 10) {
                            Text("\(index + 1)")
                                .font(.system(size: rankSize, weight: .bold, design: .rounded))
                                .foregroundStyle(index == 0 ? Theme.accent : Theme.ink3)
                                .frame(width: 22)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(entry.title)
                                    .font(.system(size: rowTitleSize, weight: .semibold))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                Text(entry.artist.isEmpty ? entry.source : entry.artist)
                                    .font(.system(size: metaSize))
                                    .foregroundStyle(Theme.ink2)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            }
                            Spacer()
                            Text("\(entry.plays) 次")
                                .font(.system(size: metaSize, weight: .medium, design: .monospaced))
                                .foregroundStyle(Theme.ink2)
                        }
                        GeometryReader { geo in
                            Capsule()
                                .fill(Theme.accent.opacity(index == 0 ? 1 : 0.45))
                                .frame(
                                    width: geo.size.width * CGFloat(entry.seconds / max(maxSeconds, 1)),
                                    height: 4
                                )
                        }
                        .frame(height: 4)
                        .padding(.leading, 32)
                    }
                }
            }
        }
    }

    private var topArtistsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "最常听的歌手")
                ForEach(Array(stats.topArtists.enumerated()), id: \.offset) { index, item in
                    HStack(spacing: 10) {
                        Text("\(index + 1)")
                            .font(.system(size: rankSize, weight: .bold, design: .rounded))
                            .foregroundStyle(index == 0 ? Theme.accent : Theme.ink3)
                            .frame(width: 22)
                        Text(item.artist)
                            .font(.system(size: rowTitleSize, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer()
                        Text(durationText(item.seconds))
                            .font(.system(size: metaSize, weight: .medium, design: .monospaced))
                            .foregroundStyle(Theme.ink2)
                    }
                }
            }
        }
    }

    private var bigNumber: String {
        let hours = stats.totalSeconds / 3600
        if hours >= 1 {
            return hours >= 10 ? String(format: "%.0f", hours) : String(format: "%.1f", hours)
        }
        return String(format: "%.0f", stats.totalSeconds / 60)
    }

    private var bigUnit: String {
        stats.totalSeconds >= 3600 ? "小时" : "分钟"
    }

    private func durationText(_ seconds: Double) -> String {
        let total = Int(seconds)
        if total >= 3600 {
            return String(format: "%.1f 小时", Double(total) / 3600)
        }
        if total >= 60 {
            return "\(total / 60) 分钟"
        }
        return "\(total) 秒"
    }
}
