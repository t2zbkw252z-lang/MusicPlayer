import SwiftUI

struct TrackRow: View {
    let track: Track
    var isCurrent: Bool = false
    var isPlaying: Bool = false
    @ObservedObject private var favorites = Favorites.shared

    @ScaledMetric(relativeTo: .subheadline) private var titleSize: CGFloat = 15
    @ScaledMetric(relativeTo: .caption) private var subtitleSize: CGFloat = 12.5
    @ScaledMetric(relativeTo: .caption) private var durationSize: CGFloat = 12

    var body: some View {
        HStack(spacing: 13) {
            ZStack {
                if let url = track.artworkURL {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Theme.accentSoft
                    }
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                } else {
                    VinylDisc(artworkURL: nil, size: 48)
                }
                if isCurrent {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(Color.black.opacity(0.35))
                        .frame(width: 48, height: 48)
                    Image(systemName: isPlaying ? "waveform" : "pause.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 48, height: 48)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(.system(size: titleSize, weight: isCurrent ? .bold : .semibold))
                    .foregroundStyle(isCurrent ? Theme.accent : Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(track.subtitle)
                    .font(.system(size: subtitleSize))
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }

            Spacer(minLength: 6)

            if favorites.contains(track) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)
            }

            Text(track.durationText)
                .font(.system(size: durationSize, design: .monospaced))
                .foregroundStyle(Theme.ink3)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Theme.panel,
                    in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                .stroke(isCurrent ? Theme.accent.opacity(0.55) : Theme.hairline,
                        lineWidth: isCurrent ? 1.5 : 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityValue(isCurrent ? (isPlaying ? "正在播放" : "已暂停") : "")
    }
}
