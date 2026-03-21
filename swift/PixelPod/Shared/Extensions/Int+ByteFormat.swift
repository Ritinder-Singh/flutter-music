import Foundation

extension Int {
    var formattedBytes: String {
        ByteCountFormatter.string(fromByteCount: Int64(self), countStyle: .file)
    }

    var formattedBytesDecimal: String {
        ByteCountFormatter.string(fromByteCount: Int64(self), countStyle: .decimal)
    }
}
