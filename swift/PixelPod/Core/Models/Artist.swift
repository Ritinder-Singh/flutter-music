import Foundation

struct Artist: Codable, Identifiable, Hashable {
    let name: String
    let albumCount: Int
    let trackCount: Int

    var id: String { name }
}
