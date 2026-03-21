import SwiftUI

struct NowPlayingView: View {
    @Environment(AudioPlayer.self) private var audioPlayer
    @Environment(\.apiClient) private var client
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                // Album art
                Group {
                    if let track = audioPlayer.currentTrack, let url = client.artURL(for: track.id) {
                        AlbumArtView(url: url)
                    } else {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(.quaternary)
                            .overlay(Image(systemName: "music.note").font(.largeTitle).foregroundStyle(.secondary))
                    }
                }
                .frame(width: 280, height: 280)
                .cornerRadius(16)
                .shadow(radius: 12)

                // Track info
                if let track = audioPlayer.currentTrack {
                    VStack(spacing: 6) {
                        Text(track.title)
                            .font(.title2.bold())
                            .lineLimit(1)
                        Text(track.artist)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Text(track.album)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 32)
                }

                // Scrubber
                VStack(spacing: 4) {
                    Slider(
                        value: Binding(
                            get: { audioPlayer.currentTime },
                            set: { audioPlayer.seek(to: $0) }
                        ),
                        in: 0...(audioPlayer.duration > 0 ? audioPlayer.duration : 1)
                    )
                    .padding(.horizontal, 32)
                    HStack {
                        Text(formatTime(audioPlayer.currentTime))
                        Spacer()
                        Text(formatTime(audioPlayer.duration))
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 36)
                }

                // Controls
                HStack(spacing: 48) {
                    Button {
                        audioPlayer.seek(to: max(0, audioPlayer.currentTime - 15))
                    } label: {
                        Image(systemName: "gobackward.15")
                            .font(.title2)
                    }

                    Button {
                        audioPlayer.isPlaying ? audioPlayer.pause() : audioPlayer.resume()
                    } label: {
                        Image(systemName: audioPlayer.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 64))
                    }

                    Button {
                        audioPlayer.seek(to: min(audioPlayer.duration, audioPlayer.currentTime + 15))
                    } label: {
                        Image(systemName: "goforward.15")
                            .font(.title2)
                    }
                }
                .foregroundStyle(.primary)

                Spacer()
            }
            .navigationTitle("Now Playing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func formatTime(_ t: TimeInterval) -> String {
        let m = Int(t) / 60
        let s = Int(t) % 60
        return String(format: "%d:%02d", m, s)
    }
}
