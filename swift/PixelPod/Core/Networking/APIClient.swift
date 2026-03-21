import Foundation

actor APIClient: APIClientProtocol {
    private let baseURL: URL
    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    init(serverURL: String) throws {
        guard let url = URL(string: serverURL.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw APIError.badURL(serverURL)
        }
        self.baseURL = url
        self.session = URLSession(configuration: .default)
        self.decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        // FastAPI serialises datetimes as "2026-03-21T09:51:00.000000" (no timezone
        // suffix, with fractional seconds) which .iso8601 rejects.
        decoder.dateDecodingStrategy = .custom { dec in
            let str = try dec.singleValueContainer().decode(String.self)
            let isoFull = ISO8601DateFormatter()
            isoFull.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let isoBasic = ISO8601DateFormatter()
            isoBasic.formatOptions = [.withInternetDateTime]
            if let d = isoFull.date(from: str) { return d }
            if let d = isoBasic.date(from: str) { return d }
            if let d = isoFull.date(from: str + "Z") { return d }
            if let d = isoBasic.date(from: str + "Z") { return d }
            throw DecodingError.dataCorruptedError(in: try dec.singleValueContainer(),
                debugDescription: "Cannot decode date: \(str)")
        }
        self.encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .iso8601
    }

    // ── Generic request helpers ───────────────────────────────────────────────

    private func request<T: Decodable>(
        _ endpoint: Endpoint,
        method: String = "GET",
        body: Data? = nil,
        contentType: String = "application/json"
    ) async throws -> T {
        let url = endpoint.path(relativeTo: baseURL)
        var req = URLRequest(url: url)
        req.httpMethod = method
        if let body {
            req.httpBody = body
            req.setValue(contentType, forHTTPHeaderField: "Content-Type")
        }
        return try await perform(req)
    }

    private func perform<T: Decodable>(_ req: URLRequest) async throws -> T {
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.serverUnreachable
        }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "(empty)"
            throw APIError.httpError(statusCode: http.statusCode, body: body)
        }
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIError.decodingError(error)
        }
    }

    private func performEmpty(_ req: URLRequest) async throws {
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.serverUnreachable
        }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "(empty)"
            throw APIError.httpError(statusCode: http.statusCode, body: body)
        }
    }

    // ── Library ───────────────────────────────────────────────────────────────

    func getTracks(sort: String = "title", limit: Int = 200, offset: Int = 0) async throws -> [Track] {
        try await request(.library(sort: sort, limit: limit, offset: offset))
    }

    func searchTracks(query: String) async throws -> [Track] {
        try await request(.search(query: query))
    }

    func getAlbums() async throws -> [Album] {
        try await request(.albums)
    }

    func getArtists() async throws -> [Artist] {
        try await request(.artists)
    }

    func refreshLibrary() async throws -> Int {
        let resp: RefreshResponse = try await request(.refreshLibrary, method: "POST")
        return resp.trackCount
    }

    func uploadTrack(fileURL: URL) async throws -> Track {
        let boundary = UUID().uuidString
        var req = URLRequest(url: Endpoint.uploadTrack.path(relativeTo: baseURL))
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let filename = fileURL.lastPathComponent
        let mimeType = mimeType(for: fileURL.pathExtension)

        let preamble = "--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"\(filename)\"\r\nContent-Type: \(mimeType)\r\n\r\n"
        let epilogue = "\r\n--\(boundary)--\r\n"
        let preambleData = Data(preamble.utf8)
        let epilogueData = Data(epilogue.utf8)

        var bodyData = preambleData
        bodyData.append(try Data(contentsOf: fileURL))
        bodyData.append(epilogueData)
        req.httpBody = bodyData
        req.setValue(String(bodyData.count), forHTTPHeaderField: "Content-Length")

        return try await perform(req)
    }

    func deleteTrack(id: String) async throws {
        var req = URLRequest(url: Endpoint.deleteTrack(id: id).path(relativeTo: baseURL))
        req.httpMethod = "DELETE"
        try await performEmpty(req)
    }

    func updateTrack(id: String, update: TrackUpdate) async throws -> Track {
        let body = try encoder.encode(update)
        return try await request(.updateTrack(id: id), method: "PATCH", body: body)
    }

    // ── Playlists ─────────────────────────────────────────────────────────────

    func getPlaylists() async throws -> [Playlist] {
        try await request(.playlists)
    }

    func createPlaylist(name: String, trackIds: [String] = []) async throws -> Playlist {
        let payload = CreatePlaylistRequest(name: name, trackIds: trackIds)
        let data = try encoder.encode(payload)
        return try await request(.createPlaylist, method: "POST", body: data)
    }

    func updatePlaylist(id: String, name: String? = nil, trackIds: [String]? = nil) async throws -> Playlist {
        let payload = UpdatePlaylistRequest(name: name, trackIds: trackIds)
        let data = try encoder.encode(payload)
        return try await request(.updatePlaylist(id: id), method: "PUT", body: data)
    }

    func deletePlaylist(id: String) async throws {
        var req = URLRequest(url: Endpoint.deletePlaylist(id: id).path(relativeTo: baseURL))
        req.httpMethod = "DELETE"
        try await performEmpty(req)
    }

    // ── Sync ──────────────────────────────────────────────────────────────────

    func getSyncStatus() async throws -> SyncStatus {
        try await request(.syncStatus)
    }

    func startSync(playlistIds: [String]? = nil, dryRun: Bool = false) async throws {
        let payload = StartSyncRequest(playlistIds: playlistIds, dryRun: dryRun)
        let data = try encoder.encode(payload)
        var req = URLRequest(url: Endpoint.startSync.path(relativeTo: baseURL))
        req.httpMethod = "POST"
        req.httpBody = data
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        try await performEmpty(req)
    }

    func cancelSync() async throws {
        var req = URLRequest(url: Endpoint.cancelSync.path(relativeTo: baseURL))
        req.httpMethod = "POST"
        try await performEmpty(req)
    }

    // ── Import ────────────────────────────────────────────────────────────────

    func importPlaylist(url: String) async throws -> ImportJob {
        let data = try encoder.encode(ImportRequest(url: url))
        return try await request(.importPlaylist, method: "POST", body: data)
    }

    func getImportQueue() async throws -> ImportQueueResponse {
        try await request(.importQueue)
    }

    func cancelImport(jobId: String) async throws {
        var req = URLRequest(url: Endpoint.cancelImport(jobId: jobId).path(relativeTo: baseURL))
        req.httpMethod = "POST"
        try await performEmpty(req)
    }

    func retryDownload(jobId: String, itemId: String) async throws {
        var req = URLRequest(url: Endpoint.retryDownload(jobId: jobId, itemId: itemId).path(relativeTo: baseURL))
        req.httpMethod = "POST"
        try await performEmpty(req)
    }

    func reviewDownload(jobId: String, itemId: String, accept: Bool) async throws {
        let data = try encoder.encode(ReviewRequest(accept: accept))
        var req = URLRequest(url: Endpoint.reviewDownload(jobId: jobId, itemId: itemId).path(relativeTo: baseURL))
        req.httpMethod = "POST"
        req.httpBody = data
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        try await performEmpty(req)
    }

    func getLinkedPlaylists() async throws -> [LinkedPlaylist] {
        let resp: LinkedPlaylistsResponse = try await request(.linkedPlaylists)
        return resp.linkedPlaylists
    }

    func deleteLinkedPlaylist(id: String) async throws {
        var req = URLRequest(url: Endpoint.deleteLinkedPlaylist(id: id).path(relativeTo: baseURL))
        req.httpMethod = "DELETE"
        try await performEmpty(req)
    }

    // ── Auth ──────────────────────────────────────────────────────────────────

    func getSpotifyAuthURL() async throws -> String {
        let resp: SpotifyAuthResponse = try await request(.spotifyAuthorize)
        return resp.authUrl
    }

    func getAuthStatus() async throws -> AuthStatus {
        try await request(.authStatus)
    }

    // ── System ────────────────────────────────────────────────────────────────

    func getStorage() async throws -> StorageInfo {
        try await request(.storage)
    }

    // ── URL helpers ───────────────────────────────────────────────────────────

    nonisolated func artURL(for trackId: String) -> URL? {
        Endpoint.trackArt(id: trackId).path(relativeTo: baseURL)
    }

    nonisolated func streamURL(for trackId: String) -> URL? {
        Endpoint.trackStream(id: trackId).path(relativeTo: baseURL)
    }

    // ── Private helpers ───────────────────────────────────────────────────────

    private func mimeType(for ext: String) -> String {
        switch ext.lowercased() {
        case "mp3": return "audio/mpeg"
        case "flac": return "audio/flac"
        case "m4a": return "audio/mp4"
        case "ogg": return "audio/ogg"
        case "wav": return "audio/wav"
        case "aac": return "audio/aac"
        default: return "application/octet-stream"
        }
    }
}

// ── Private request/response types ───────────────────────────────────────────

private struct RefreshResponse: Decodable {
    let trackCount: Int
}

private struct CreatePlaylistRequest: Encodable {
    let name: String
    let trackIds: [String]
}

private struct UpdatePlaylistRequest: Encodable {
    let name: String?
    let trackIds: [String]?
}

private struct StartSyncRequest: Encodable {
    let playlistIds: [String]?
    let dryRun: Bool
}

private struct ImportRequest: Encodable {
    let url: String
}

private struct ReviewRequest: Encodable {
    let accept: Bool
}

private struct SpotifyAuthResponse: Decodable {
    let authUrl: String
}

private struct LinkedPlaylistsResponse: Decodable {
    let linkedPlaylists: [LinkedPlaylist]
}
