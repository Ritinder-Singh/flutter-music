import SwiftUI

struct TrackRowView: View {
    let track: Track
    @Environment(\.apiClient) private var client

    var body: some View {
        HStack(spacing: 12) {
            AlbumArtView(url: client.artURL(for: track.id))
                .frame(width: 48, height: 48)
                .cornerRadius(6)
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.body)
                    .lineLimit(1)
                Text(track.artist)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Text(track.durationFormatted)
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .padding(.vertical, 2)
    }
}
