import Foundation
import Observation

@Observable
@MainActor
final class PlaylistsViewModel {
    var playlists: [Playlist] = []
    var isLoading = false
    var error: String?

    private let client: any APIClientProtocol

    init(client: any APIClientProtocol) {
        self.client = client
    }

    func load() async {
        guard !isLoading else { return }
        isLoading = true
        error = nil
        do {
            playlists = try await client.getPlaylists()
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }

    func createPlaylist(name: String) async {
        do {
            let pl = try await client.createPlaylist(name: name, trackIds: [])
            playlists.append(pl)
        } catch {
            self.error = error.localizedDescription
        }
    }

    func deletePlaylist(_ playlist: Playlist) async {
        do {
            try await client.deletePlaylist(id: playlist.id)
            playlists.removeAll { $0.id == playlist.id }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
