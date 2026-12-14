import SwiftUI

/// 统计（Fathom Veil）：月桂 hero 数字 + 瓦片行 + 白色条形图（峰值纯白）。
struct StatsView: View {
    @ObservedObject private var stats = ListeningStats.shared

    @ScaledMetric(relativeTo: .largeTitle) private var heroNumberSize: CGFloat = FV.TypeSize.heroFigure
    @ScaledMetric(relativeTo: .title3) private var cardValueSize: CGFloat = FV.TypeSize.tileFigure
    @ScaledMetric(relativeTo: .subheadline) private var rowTitleSize: CGFloat = FV.TypeSize.body
    @ScaledMetric(relativeTo: .footnote) private var rankSize: CGFloat = FV.TypeSize.caption
    @ScaledMetric(relativeTo: .caption) private var captionSize: CGFloat = FV.TypeSize.caption
    @ScaledMetric(relativeTo: .caption) private var metaSize: CGFloat = 13

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "统计", subtitle: "你和唱片相处的时间")

            ScrollView {
                VStack(spacing: FV.Space.gap) {
                    laurelHero
                        .padding(.vertical, 10)

                    HStack(spacing: FV.Space.gap) {
                        statTile(kicker: "今天", value: durationText(stats.todaySeconds))
                        statTile(kicker: "播放次数", value: "\(stats.totalPlays) 次")
                    }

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
                .padding(.horizontal, FV.Space.cardMargin)
                .padding(.bottom, 16)
            }
        }
    }

    /// 月桂 hero：累计聆听是这屏唯一的数字，浮在裸地面上
    private var laurelHero: some View {
        VStack(spacing: 8) {
            HStack(alignment: .center, spacing: 14) {
                LaurelSpray()
                VStack(spacing: 0) {
                    Text(bigNumber)
                        .font(FV.font(heroNumberSize, .medium))
                        .foregroundStyle(FV.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text("累计聆听 · \(bigUnit)")
                        .font(FV.font(FV.TypeSize.rowTitle, .medium))
                        .foregroundStyle(FV.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                LaurelSpray(mirrored: true)
            }
            Text("共 \(stats.entries.count) 首歌被你放过。")
                .font(FV.font(FV.TypeSize.body))
                .foregroundStyle(FV.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("累计聆听 \(bigNumber) \(bigUnit)，共 \(stats.entries.count) 首歌被你放过")
    }

    private func statTile(kicker: String, value: String) -> some View {
        GlassCard(padding: 14, radius: FV.Radius.tile) {
            VStack(alignment: .leading, spacing: 4) {
                FVKicker(text: kicker)
                Text(value)
                    .font(FV.font(cardValueSize, .medium))
                    .foregroundStyle(FV.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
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
                    topTrackRow(index: index, entry: entry, maxSeconds: maxSeconds)
                }
            }
        }
    }

    private func topTrackRow(index: Int, entry: ListeningStats.Entry, maxSeconds: Double) -> some View {
                    VStack(spacing: 6) {
                        HStack(spacing: 10) {
                            Text("\(index + 1)")
                                .font(FV.font(rankSize, .medium))
                                .foregroundStyle(index == 0 ? FV.text : FV.textLabel)
                                .frame(width: 22)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(entry.title)
                                    .font(FV.font(rowTitleSize, .medium))
                                    .foregroundStyle(FV.text)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                Text(entry.artist.isEmpty ? entry.source : entry.artist)
                                    .font(FV.font(metaSize))
                                    .foregroundStyle(FV.textSecondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            }
                            Spacer()
                            Text("\(entry.plays) 次")
                                .font(FV.font(metaSize, .medium))
                                .monospacedDigit()
                                .foregroundStyle(FV.textSecondary)
                        }
                        // 条形图语法：透明白 30%，只有峰值纯白，圆头
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(FV.progressTrack)
                                Capsule()
                                    .fill(index == 0 ? FV.capsule : FV.chartBar)
                                    .frame(
                                        width: geo.size.width * CGFloat(entry.seconds / max(maxSeconds, 1))
                                    )
                            }
                        }
                        .frame(height: 6)
                        .padding(.leading, 32)
                    }
    }

    private var topArtistsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: "最常听的歌手")
                ForEach(Array(stats.topArtists.enumerated()), id: \.offset) { index, item in
                    HStack(spacing: 10) {
                        Text("\(index + 1)")
                            .font(FV.font(rankSize, .medium))
                            .foregroundStyle(index == 0 ? FV.text : FV.textLabel)
                            .frame(width: 22)
                        Text(item.artist)
                            .font(FV.font(rowTitleSize, .medium))
                            .foregroundStyle(FV.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer()
                        Text(durationText(item.seconds))
                            .font(FV.font(metaSize, .medium))
                            .monospacedDigit()
                            .foregroundStyle(FV.textSecondary)
                    }
                    .frame(minHeight: FV.minTouch)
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
