import Foundation
import Observation

@Observable
@MainActor
final class SearchViewModel {
    var query = ""
    var results: [Track] = []
    var isSearching = false
    var error: String?

    private let client: any APIClientProtocol
    private var searchTask: Task<Void, Never>?

    init(client: any APIClientProtocol) {
        self.client = client
    }

    func search() {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else {
            results = []
            return
        }
        searchTask?.cancel()
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            isSearching = true
            error = nil
            do {
                results = try await client.searchTracks(query: q)
            } catch {
                if !Task.isCancelled {
                    self.error = error.localizedDescription
                }
            }
            isSearching = false
        }
    }
}
