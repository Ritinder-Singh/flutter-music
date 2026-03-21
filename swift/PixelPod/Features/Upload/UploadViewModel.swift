import Foundation
import Observation

@Observable
@MainActor
final class UploadViewModel {
    var isUploading = false
    var uploadedTrack: Track?
    var error: String?

    private let client: any APIClientProtocol

    init(client: any APIClientProtocol) {
        self.client = client
    }

    func upload(fileURL: URL) async {
        isUploading = true
        uploadedTrack = nil
        error = nil
        do {
            uploadedTrack = try await client.uploadTrack(fileURL: fileURL)
        } catch {
            self.error = error.localizedDescription
        }
        isUploading = false
    }
}
