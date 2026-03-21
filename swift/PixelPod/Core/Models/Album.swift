import Foundation

struct Album: Codable, Identifiable, Hashable {
    let name: String
    let artist: String
    let trackCount: Int
    let year: Int?

    var id: String { "\(artist)_\(name)" }
}
