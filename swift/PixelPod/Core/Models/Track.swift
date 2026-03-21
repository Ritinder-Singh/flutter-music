import Foundation

struct Track: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let artist: String
    let album: String
    let duration: Double
    let filePath: String
    let format: String
    let trackNumber: Int?
    let year: Int?
    let isrc: String?

    var durationFormatted: String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

struct TrackUpdate: Encodable {
    var title: String?
    var artist: String?
    var album: String?
    var year: Int?

    var isEmpty: Bool {
        title == nil && artist == nil && album == nil && year == nil
    }
}
