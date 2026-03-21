import SwiftUI

struct AlbumDetailView: View {
    let album: Album
    @Environment(\.apiClient) private var client
    @Environment(AudioPlayer.self) private var audioPlayer
    @State private var tracks: [Track] = []
    @State private var isLoading = true

    var body: some View {
        Group {
            if isLoading {
                LoadingView()
            } else if tracks.isEmpty {
                ContentUnavailableView("No Tracks", systemImage: "music.note")
            } else {
                List(tracks) { track in
                    Button {
                        if let url = client.streamURL(for: track.id) {
                            audioPlayer.play(track: track, streamURL: url)
                        }
                    } label: {
                        TrackRowView(track: track)
                    }
                    .foregroundStyle(.primary)
                }
            }
        }
        .navigationTitle(album.name)
        .navigationBarTitleDisplayMode(.large)
        .task {
            do {
                let all = try await client.getTracks()
                tracks = all.filter { $0.album == album.name && $0.artist == album.artist }
            } catch {}
            isLoading = false
        }
    }
}
