import Foundation
import Observation

enum SortOrder: String, CaseIterable, Identifiable {
    case title, artist, album, duration
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
}

@Observable
@MainActor
final class LibraryViewModel {
    var tracks: [Track] = []
    var isLoading = false
    var error: String?
    var sortOrder: SortOrder = .title

    private let client: any APIClientProtocol

    init(client: any APIClientProtocol) {
        self.client = client
    }

    func load() async {
        guard !isLoading else { return }
        isLoading = true
        error = nil
        do {
            tracks = try await client.getTracks(sort: sortOrder.rawValue, limit: 1000, offset: 0)
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }

    func refresh() async {
        isLoading = true
        error = nil
        do {
            tracks = try await client.getTracks(sort: sortOrder.rawValue, limit: 1000, offset: 0)
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }

    func deleteTrack(_ track: Track) async {
        do {
            try await client.deleteTrack(id: track.id)
            tracks.removeAll { $0.id == track.id }
        } catch {
            self.error = error.localizedDescription
        }
    }

    func changeSortOrder(_ order: SortOrder) async {
        sortOrder = order
        await load()
    }
}
