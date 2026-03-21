import SwiftUI

struct ArtistDetailView: View {
    let artist: Artist
    @Environment(\.apiClient) private var client
    @State private var albums: [Album] = []
    @State private var isLoading = true
    @State private var error: String?

    var body: some View {
        Group {
            if isLoading {
                LoadingView()
            } else if let error {
                ErrorView(message: error) { Task { await load() } }
            } else if albums.isEmpty {
                ContentUnavailableView("No Albums", systemImage: "square.stack.3d.up")
            } else {
                List(albums) { album in
                    NavigationLink {
                        AlbumDetailView(album: album)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(album.name).font(.body)
                            if let year = album.year {
                                Text(String(year)).font(.subheadline).foregroundStyle(.secondary)
                            }
                            Text("\(album.trackCount) tracks").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle(artist.name)
        .task { await load() }
    }

    private func load() async {
        isLoading = true
        error = nil
        do {
            let all = try await client.getAlbums()
            albums = all.filter { $0.artist == artist.name }
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }
}
