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
