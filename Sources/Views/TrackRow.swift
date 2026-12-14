import SwiftUI

struct TrackRow: View {
    let track: Track
    var isCurrent: Bool = false
    var isPlaying: Bool = false
    @ObservedObject private var favorites = Favorites.shared

    @ScaledMetric(relativeTo: .headline) private var titleSize: CGFloat = FV.TypeSize.navTitle
    @ScaledMetric(relativeTo: .footnote) private var subtitleSize: CGFloat = FV.TypeSize.caption
    @ScaledMetric(relativeTo: .caption) private var durationSize: CGFloat = 12

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                if let url = track.artworkURL {
                    ArtworkImage(url: url, targetSize: 56)
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: FV.Radius.thumb, style: .continuous))
                        .pictureOutline(radius: FV.Radius.thumb)
                } else {
                    VinylDisc(artworkURL: nil, size: 56)
                }
                if isCurrent {
                    RoundedRectangle(cornerRadius: FV.Radius.thumb, style: .continuous)
                        .fill(FV.pictureScrim.opacity(0.45))
                        .frame(width: 56, height: 56)
                    Image(systemName: isPlaying ? "waveform" : "pause.fill")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(FV.text)
                }
            }
            .frame(width: 56, height: 56)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(FV.font(titleSize, .medium))
                    .foregroundStyle(FV.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(track.subtitle)
                    .font(FV.font(subtitleSize))
                    .foregroundStyle(FV.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }

            Spacer(minLength: 6)

            if favorites.contains(track) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(FV.capsule)
                    .accessibilityHidden(true)
            }

            Text(track.durationText)
                .font(FV.font(durationSize, .medium))
                .monospacedDigit()
                .foregroundStyle(FV.textSecondary)
        }
        .padding(.leading, 10)
        .padding(.trailing, 18)
        .padding(.vertical, 10)
        .veil(opacity: isCurrent ? 0.17 : 0.10)
        .contentShape(RoundedRectangle(cornerRadius: FV.Radius.veil, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityValue(isCurrent ? (isPlaying ? "正在播放" : "已暂停") : "")
    }
}
