import Foundation
@testable import PixelPod

final class MockAPIClient: APIClientProtocol, @unchecked Sendable {
    // Configurable return values
    var tracksToReturn: [Track] = []
    var albumsToReturn: [Album] = []
    var artistsToReturn: [Artist] = []
    var playlistsToReturn: [Playlist] = []
    var syncStatusToReturn = SyncStatus()
    var importJobToReturn: ImportJob?
    var importQueueToReturn = ImportQueueResponse(jobs: [])
    var linkedPlaylistsToReturn: [LinkedPlaylist] = []
    var uploadedTrackToReturn: Track?
    var updatedTrackToReturn: Track?
    var storageToReturn: StorageInfo?
    var authStatusToReturn = AuthStatus(spotifyConnected: false, youtubeCookiesPresent: false)
    var spotifyAuthURLToReturn = "https://accounts.spotify.com/authorize?test=1"

    var errorToThrow: Error?

    // Call tracking
    var didCallDeleteTrack: String?
    var didCallUpdateTrack: (id: String, update: TrackUpdate)?
    var didCallUpload: URL?
    var didCallStartSync = false
    var didCallCancelSync = false
    var didCallImportPlaylist: String?
    var didCallCancelImport: String?

    private func maybeThrow() throws {
        if let e = errorToThrow { throw e }
    }

    func getTracks(sort: String, limit: Int, offset: Int) async throws -> [Track] {
        try maybeThrow(); return tracksToReturn
    }
    func searchTracks(query: String) async throws -> [Track] {
        try maybeThrow(); return tracksToReturn
    }
    func getAlbums() async throws -> [Album] {
        try maybeThrow(); return albumsToReturn
    }
    func getArtists() async throws -> [Artist] {
        try maybeThrow(); return artistsToReturn
    }
    func refreshLibrary() async throws -> Int {
        try maybeThrow(); return tracksToReturn.count
    }
    func uploadTrack(fileURL: URL) async throws -> Track {
        try maybeThrow()
        didCallUpload = fileURL
        return uploadedTrackToReturn ?? tracksToReturn.first!
    }
    func deleteTrack(id: String) async throws {
        try maybeThrow(); didCallDeleteTrack = id
    }
    func updateTrack(id: String, update: TrackUpdate) async throws -> Track {
        try maybeThrow()
        didCallUpdateTrack = (id, update)
        return updatedTrackToReturn ?? tracksToReturn.first!
    }
    func getPlaylists() async throws -> [Playlist] {
        try maybeThrow(); return playlistsToReturn
    }
    func createPlaylist(name: String, trackIds: [String]) async throws -> Playlist {
        try maybeThrow()
        return Playlist(id: UUID().uuidString, name: name, trackIds: trackIds, createdAt: .now, updatedAt: .now)
    }
    func updatePlaylist(id: String, name: String?, trackIds: [String]?) async throws -> Playlist {
        try maybeThrow()
        return playlistsToReturn.first { $0.id == id } ?? Playlist(id: id, name: name ?? "", trackIds: trackIds ?? [], createdAt: .now, updatedAt: .now)
    }
    func deletePlaylist(id: String) async throws { try maybeThrow() }
    func getSyncStatus() async throws -> SyncStatus {
        try maybeThrow(); return syncStatusToReturn
    }
    func startSync(playlistIds: [String]?, dryRun: Bool) async throws {
        try maybeThrow(); didCallStartSync = true
    }
    func cancelSync() async throws {
        try maybeThrow(); didCallCancelSync = true
    }
    func importPlaylist(url: String) async throws -> ImportJob {
        try maybeThrow()
        didCallImportPlaylist = url
        guard let job = importJobToReturn else { throw APIError.serverUnreachable }
        return job
    }
    func getImportQueue() async throws -> ImportQueueResponse {
        try maybeThrow(); return importQueueToReturn
    }
    func cancelImport(jobId: String) async throws {
        try maybeThrow(); didCallCancelImport = jobId
    }
    func retryDownload(jobId: String, itemId: String) async throws { try maybeThrow() }
    func reviewDownload(jobId: String, itemId: String, accept: Bool) async throws { try maybeThrow() }
    func getLinkedPlaylists() async throws -> [LinkedPlaylist] {
        try maybeThrow(); return linkedPlaylistsToReturn
    }
    func deleteLinkedPlaylist(id: String) async throws { try maybeThrow() }
    func getSpotifyAuthURL() async throws -> String {
        try maybeThrow(); return spotifyAuthURLToReturn
    }
    func getAuthStatus() async throws -> AuthStatus {
        try maybeThrow(); return authStatusToReturn
    }
    func getStorage() async throws -> StorageInfo {
        try maybeThrow()
        guard let s = storageToReturn else { throw APIError.serverUnreachable }
        return s
    }
    func artURL(for trackId: String) -> URL? { nil }
    func streamURL(for trackId: String) -> URL? { nil }
}
