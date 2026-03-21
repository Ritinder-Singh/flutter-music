import Foundation

enum Endpoint {
    // Library
    case library(sort: String = "title", limit: Int = 200, offset: Int = 0)
    case search(query: String)
    case albums
    case artists
    case trackArt(id: String)
    case trackStream(id: String)
    case uploadTrack
    case deleteTrack(id: String)
    case updateTrack(id: String)
    case refreshLibrary

    // Playlists
    case playlists
    case createPlaylist
    case updatePlaylist(id: String)
    case deletePlaylist(id: String)

    // Sync
    case syncStatus
    case startSync
    case cancelSync

    // Import
    case importPlaylist
    case importQueue
    case cancelImport(jobId: String)
    case retryDownload(jobId: String, itemId: String)
    case reviewDownload(jobId: String, itemId: String)
    case linkedPlaylists
    case createLinkedPlaylist
    case deleteLinkedPlaylist(id: String)

    // Auth
    case spotifyAuthorize
    case authStatus

    // System
    case storage

    func path(relativeTo baseURL: URL) -> URL {
        switch self {
        case .library(let sort, let limit, let offset):
            let base = baseURL.appendingPathComponent("library")
            guard var c = URLComponents(url: base, resolvingAgainstBaseURL: false) else { return base }
            c.queryItems = [
                URLQueryItem(name: "sort", value: sort),
                URLQueryItem(name: "limit", value: String(limit)),
                URLQueryItem(name: "offset", value: String(offset)),
            ]
            return c.url ?? base
        case .search(let q):
            let base = baseURL.appendingPathComponent("library/search")
            guard var c = URLComponents(url: base, resolvingAgainstBaseURL: false) else { return base }
            c.queryItems = [URLQueryItem(name: "q", value: q)]
            return c.url ?? base
        case .albums:
            return baseURL.appendingPathComponent("library/albums")
        case .artists:
            return baseURL.appendingPathComponent("library/artists")
        case .trackArt(let id):
            return baseURL.appendingPathComponent("library/track/\(id)/art")
        case .trackStream(let id):
            return baseURL.appendingPathComponent("library/track/\(id)/stream")
        case .uploadTrack:
            return baseURL.appendingPathComponent("library/upload")
        case .deleteTrack(let id):
            return baseURL.appendingPathComponent("library/track/\(id)")
        case .updateTrack(let id):
            return baseURL.appendingPathComponent("library/track/\(id)")
        case .refreshLibrary:
            return baseURL.appendingPathComponent("library/refresh")
        case .playlists:
            return baseURL.appendingPathComponent("playlists")
        case .createPlaylist:
            return baseURL.appendingPathComponent("playlists")
        case .updatePlaylist(let id):
            return baseURL.appendingPathComponent("playlists/\(id)")
        case .deletePlaylist(let id):
            return baseURL.appendingPathComponent("playlists/\(id)")
        case .syncStatus:
            return baseURL.appendingPathComponent("sync/status")
        case .startSync:
            return baseURL.appendingPathComponent("sync/start")
        case .cancelSync:
            return baseURL.appendingPathComponent("sync/cancel")
        case .importPlaylist:
            return baseURL.appendingPathComponent("import/playlist")
        case .importQueue:
            return baseURL.appendingPathComponent("import/queue")
        case .cancelImport(let jobId):
            return baseURL.appendingPathComponent("import/cancel/\(jobId)")
        case .retryDownload(let jobId, let itemId):
            return baseURL.appendingPathComponent("import/retry/\(jobId)/\(itemId)")
        case .reviewDownload(let jobId, let itemId):
            return baseURL.appendingPathComponent("import/review/\(jobId)/\(itemId)")
        case .linkedPlaylists:
            return baseURL.appendingPathComponent("import/linked")
        case .createLinkedPlaylist:
            return baseURL.appendingPathComponent("import/linked")
        case .deleteLinkedPlaylist(let id):
            return baseURL.appendingPathComponent("import/linked/\(id)")
        case .spotifyAuthorize:
            return baseURL.appendingPathComponent("auth/spotify/authorize")
        case .authStatus:
            return baseURL.appendingPathComponent("auth/status")
        case .storage:
            return baseURL.appendingPathComponent("system/storage")
        }
    }
}
