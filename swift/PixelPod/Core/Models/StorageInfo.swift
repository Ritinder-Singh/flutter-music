import Foundation

struct StorageInfo: Codable {
    let piTotalBytes: Int
    let piUsedBytes: Int
    let piFreeBytes: Int
    let librarySizeBytes: Int
    let trackCount: Int
    let byFormat: [String: Int]
    let ipodConnected: Bool
    let ipodTotalBytes: Int?
    let ipodFreeBytes: Int?
}

struct AuthStatus: Codable {
    let spotifyConnected: Bool
    let youtubeCookiesPresent: Bool
}
