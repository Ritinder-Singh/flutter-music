import SwiftUI

@main
struct PixelPodApp: App {
    @State private var settings = AppSettings.shared
    @State private var audioPlayer = AudioPlayer()
    @State private var apiClient: (any APIClientProtocol)?

    var body: some Scene {
        WindowGroup {
            Group {
                if !settings.hasCompletedOnboarding || settings.serverURL.isEmpty {
                    OnboardingView()
                } else {
                    ContentView()
                }
            }
            .environment(settings)
            .environment(audioPlayer)
            .environment(\.apiClient, resolvedClient)
            .onChange(of: settings.serverURL) {
                rebuildClient()
            }
            .onAppear {
                rebuildClient()
            }
        }
    }

    private var resolvedClient: any APIClientProtocol {
        apiClient ?? FallbackAPIClient()
    }

    private func rebuildClient() {
        apiClient = try? APIClient(serverURL: settings.serverURL)
    }
}

// ── Environment key for APIClient ────────────────────────────────────────────

struct APIClientKey: EnvironmentKey {
    static let defaultValue: any APIClientProtocol = FallbackAPIClient()
}

extension EnvironmentValues {
    var apiClient: any APIClientProtocol {
        get { self[APIClientKey.self] }
        set { self[APIClientKey.self] = newValue }
    }
}

/// Placeholder client used before the server URL is configured.
private struct FallbackAPIClient: APIClientProtocol {
    func getTracks(sort: String, limit: Int, offset: Int) async throws -> [Track] { [] }
    func searchTracks(query: String) async throws -> [Track] { [] }
    func getAlbums() async throws -> [Album] { [] }
    func getArtists() async throws -> [Artist] { [] }
    func refreshLibrary() async throws -> Int { 0 }
    func uploadTrack(fileURL: URL) async throws -> Track { throw APIError.serverUnreachable }
    func deleteTrack(id: String) async throws { throw APIError.serverUnreachable }
    func updateTrack(id: String, update: TrackUpdate) async throws -> Track { throw APIError.serverUnreachable }
    func getPlaylists() async throws -> [Playlist] { [] }
    func createPlaylist(name: String, trackIds: [String]) async throws -> Playlist { throw APIError.serverUnreachable }
    func updatePlaylist(id: String, name: String?, trackIds: [String]?) async throws -> Playlist { throw APIError.serverUnreachable }
    func deletePlaylist(id: String) async throws { throw APIError.serverUnreachable }
    func getSyncStatus() async throws -> SyncStatus { SyncStatus() }
    func startSync(playlistIds: [String]?, dryRun: Bool) async throws { throw APIError.serverUnreachable }
    func cancelSync() async throws {}
    func importPlaylist(url: String) async throws -> ImportJob { throw APIError.serverUnreachable }
    func getImportQueue() async throws -> ImportQueueResponse { ImportQueueResponse(jobs: []) }
    func cancelImport(jobId: String) async throws {}
    func retryDownload(jobId: String, itemId: String) async throws {}
    func reviewDownload(jobId: String, itemId: String, accept: Bool) async throws {}
    func getLinkedPlaylists() async throws -> [LinkedPlaylist] { [] }
    func deleteLinkedPlaylist(id: String) async throws {}
    func getSpotifyAuthURL() async throws -> String { throw APIError.serverUnreachable }
    func getAuthStatus() async throws -> AuthStatus { AuthStatus(spotifyConnected: false, youtubeCookiesPresent: false) }
    func getStorage() async throws -> StorageInfo { throw APIError.serverUnreachable }
    func artURL(for trackId: String) -> URL? { nil }
    func streamURL(for trackId: String) -> URL? { nil }
}
