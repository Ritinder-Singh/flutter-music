import Foundation
import Observation

@Observable
@MainActor
final class AlbumsViewModel {
    var albums: [Album] = []
    var isLoading = false
    var error: String?

    private let client: any APIClientProtocol

    init(client: any APIClientProtocol) {
        self.client = client
    }

    func load() async {
        guard !isLoading else { return }
        isLoading = true
        error = nil
        do {
            albums = try await client.getAlbums()
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }
}
