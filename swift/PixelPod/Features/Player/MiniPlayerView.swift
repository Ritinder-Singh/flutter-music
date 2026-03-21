import SwiftUI

struct MiniPlayerView: View {
    @Environment(AudioPlayer.self) private var audioPlayer
    @State private var showNowPlaying = false

    var body: some View {
        if let track = audioPlayer.currentTrack {
            Button {
                showNowPlaying = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "music.note")
                        .frame(width: 40, height: 40)
                        .background(.quaternary)
                        .cornerRadius(6)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.footnote.bold())
                            .lineLimit(1)
                        Text(track.artist)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    Button {
                        audioPlayer.isPlaying ? audioPlayer.pause() : audioPlayer.resume()
                    } label: {
                        Image(systemName: audioPlayer.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title3)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 4)

                    Button {
                        audioPlayer.stop()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.subheadline)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 8)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial)
                .cornerRadius(14)
                .shadow(radius: 4, y: 2)
                .padding(.horizontal, 8)
            }
            .buttonStyle(.plain)
            .sheet(isPresented: $showNowPlaying) {
                NowPlayingView()
            }
        }
    }
}
