import Foundation

enum DownloadItemStatus: String, Codable {
    case pending, downloading, verifying, confirmed, needsReview = "needs_review"
    case failed, cancelled, skipped
}

enum QueueStatus: String, Codable {
    case pending, running, completed, failed, cancelled
}

struct DownloadItem: Codable, Identifiable {
    let id: String
    let jobId: String
    let title: String
    let artist: String
    let isrc: String?
    let sourceUrl: String?
    let service: String
    let status: DownloadItemStatus
    let error: String?
    let confidenceScore: Double?
    let trackId: String?
    let createdAt: Date?
    let updatedAt: Date?
}

struct ImportJob: Codable, Identifiable {
    let id: String
    let sourceUrl: String
    let service: String
    let playlistName: String
    let playlistId: String?
    let status: QueueStatus
    let totalTracks: Int
    let items: [DownloadItem]
    let createdAt: Date?
    let updatedAt: Date?

    var confirmedCount: Int { items.filter { $0.status == .confirmed }.count }
    var needsReviewCount: Int { items.filter { $0.status == .needsReview }.count }
    var failedCount: Int { items.filter { $0.status == .failed }.count }
    var pendingCount: Int { items.filter { $0.status == .pending }.count }
}

struct ImportQueueResponse: Decodable {
    let jobs: [ImportJob]
}
