import Foundation
import Observation

@Observable
@MainActor
final class PlaylistDetailViewModel {
    var tracks: [Track] = []
    var allLibraryTracks: [Track] = []
    var isLoading = false
    var error: String?

    let playlist: Playlist
    private let client: any APIClientProtocol

    init(playlist: Playlist, client: any APIClientProtocol) {
        self.playlist = playlist
        self.client = client
    }

    func load() async {
        isLoading = true
        error = nil
        do {
            let all = try await client.getTracks()
            let idSet = Set(playlist.trackIds)
            let ordered = playlist.trackIds.compactMap { id in all.first { $0.id == id } }
            tracks = ordered
            allLibraryTracks = all.filter { !idSet.contains($0.id) }
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }

    func removeTrack(_ track: Track) async {
        let newIds = playlist.trackIds.filter { $0 != track.id }
        do {
            _ = try await client.updatePlaylist(id: playlist.id, name: nil, trackIds: newIds)
            tracks.removeAll { $0.id == track.id }
            allLibraryTracks.append(track)
        } catch {
            self.error = error.localizedDescription
        }
    }

    func addTrack(_ track: Track) async {
        let newIds = playlist.trackIds + [track.id]
        do {
            _ = try await client.updatePlaylist(id: playlist.id, name: nil, trackIds: newIds)
            tracks.append(track)
            allLibraryTracks.removeAll { $0.id == track.id }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
