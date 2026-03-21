import Foundation
import Observation

@Observable
@MainActor
final class ArtistsViewModel {
    var artists: [Artist] = []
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
            artists = try await client.getArtists()
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }
}
