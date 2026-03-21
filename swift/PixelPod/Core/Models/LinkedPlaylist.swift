import Foundation

struct LinkedPlaylist: Codable, Identifiable {
    let id: String
    let sourceUrl: String
    let service: String
    let pixelpodPlaylistId: String
    let playlistName: String
    let lastSyncedAt: Date?
    let schedule: String
    let createdAt: Date?
}
