import Foundation

struct Playlist: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let trackIds: [String]
    let createdAt: Date?
    let updatedAt: Date?
}
