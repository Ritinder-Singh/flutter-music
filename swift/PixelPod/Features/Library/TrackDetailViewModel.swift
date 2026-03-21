import Foundation
import Observation

@Observable
@MainActor
final class TrackDetailViewModel {
    var title: String
    var artist: String
    var album: String
    var year: String

    var isSaving = false
    var isDeleting = false
    var saveError: String?
    var deleteError: String?
    var didDelete = false

    private let track: Track
    private let client: any APIClientProtocol

    init(track: Track, client: any APIClientProtocol) {
        self.track = track
        self.client = client
        self.title = track.title
        self.artist = track.artist
        self.album = track.album
        self.year = track.year.map { String($0) } ?? ""
    }

    var hasChanges: Bool {
        title != track.title
        || artist != track.artist
        || album != track.album
        || year != (track.year.map { String($0) } ?? "")
    }

    func saveMetadata() async {
        guard hasChanges else { return }
        isSaving = true
        saveError = nil
        let update = TrackUpdate(
            title: title != track.title ? title : nil,
            artist: artist != track.artist ? artist : nil,
            album: album != track.album ? album : nil,
            year: (year != (track.year.map { String($0) } ?? "")) ? Int(year) : nil
        )
        do {
            _ = try await client.updateTrack(id: track.id, update: update)
        } catch {
            saveError = error.localizedDescription
        }
        isSaving = false
    }

    func deleteTrack() async {
        isDeleting = true
        deleteError = nil
        do {
            try await client.deleteTrack(id: track.id)
            didDelete = true
        } catch {
            deleteError = error.localizedDescription
        }
        isDeleting = false
    }
}
