import Testing
@testable import PixelPod

@MainActor
struct LibraryViewModelTests {
    private func makeTrack(id: String = "1", title: String = "Track 1") -> Track {
        Track(id: id, title: title, artist: "Artist", album: "Album",
              duration: 200, filePath: "/tmp/test.mp3", format: "mp3",
              trackNumber: nil, year: nil, isrc: nil)
    }

    @Test func loadPopulatesTracks() async {
        let mock = MockAPIClient()
        mock.tracksToReturn = [makeTrack()]
        let vm = LibraryViewModel(client: mock)
        await vm.load()
        #expect(vm.tracks.count == 1)
        #expect(vm.error == nil)
        #expect(!vm.isLoading)
    }

    @Test func loadSetsErrorOnFailure() async {
        let mock = MockAPIClient()
        mock.errorToThrow = APIError.serverUnreachable
        let vm = LibraryViewModel(client: mock)
        await vm.load()
        #expect(vm.tracks.isEmpty)
        #expect(vm.error != nil)
    }

    @Test func deleteRemovesTrackLocally() async {
        let track = makeTrack()
        let mock = MockAPIClient()
        mock.tracksToReturn = [track]
        let vm = LibraryViewModel(client: mock)
        await vm.load()
        await vm.deleteTrack(track)
        #expect(vm.tracks.isEmpty)
        #expect(mock.didCallDeleteTrack == track.id)
    }

    @Test func deleteSetErrorOnFailure() async {
        let track = makeTrack()
        let mock = MockAPIClient()
        mock.tracksToReturn = [track]
        mock.errorToThrow = APIError.httpError(statusCode: 404, body: "Not found")
        let vm = LibraryViewModel(client: mock)
        vm.tracks = [track]
        await vm.deleteTrack(track)
        #expect(vm.error != nil)
    }
}
