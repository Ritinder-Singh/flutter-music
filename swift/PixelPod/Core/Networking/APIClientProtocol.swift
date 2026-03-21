import Foundation

protocol APIClientProtocol: Sendable {
    // Library
    func getTracks(sort: String, limit: Int, offset: Int) async throws -> [Track]
    func getTracks() async throws -> [Track]
    func searchTracks(query: String) async throws -> [Track]
    func getAlbums() async throws -> [Album]
    func getArtists() async throws -> [Artist]
    func refreshLibrary() async throws -> Int
    func uploadTrack(fileURL: URL) async throws -> Track
    func deleteTrack(id: String) async throws
    func updateTrack(id: String, update: TrackUpdate) async throws -> Track

    // Playlists
    func getPlaylists() async throws -> [Playlist]
    func createPlaylist(name: String, trackIds: [String]) async throws -> Playlist
    func updatePlaylist(id: String, name: String?, trackIds: [String]?) async throws -> Playlist
    func deletePlaylist(id: String) async throws

    // Sync
    func getSyncStatus() async throws -> SyncStatus
    func startSync(playlistIds: [String]?, dryRun: Bool) async throws
    func cancelSync() async throws

    // Import
    func importPlaylist(url: String) async throws -> ImportJob
    func getImportQueue() async throws -> ImportQueueResponse
    func cancelImport(jobId: String) async throws
    func retryDownload(jobId: String, itemId: String) async throws
    func reviewDownload(jobId: String, itemId: String, accept: Bool) async throws
    func getLinkedPlaylists() async throws -> [LinkedPlaylist]
    func deleteLinkedPlaylist(id: String) async throws

    // Auth
    func getSpotifyAuthURL() async throws -> String
    func getAuthStatus() async throws -> AuthStatus

    // System
    func getStorage() async throws -> StorageInfo

    // URL helpers (no network call)
    func artURL(for trackId: String) -> URL?
    func streamURL(for trackId: String) -> URL?
}

extension APIClientProtocol {
    func getTracks() async throws -> [Track] {
        try await getTracks(sort: "title", limit: 200, offset: 0)
    }
}
