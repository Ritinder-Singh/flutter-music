import Testing
@testable import PixelPod

@MainActor
struct PlaylistsViewModelTests {
    private func makePlaylist(id: String = "pl1", name: String = "Test") -> Playlist {
        Playlist(id: id, name: name, trackIds: [], createdAt: .now, updatedAt: .now)
    }

    @Test func loadPopulatesPlaylists() async {
        let mock = MockAPIClient()
        mock.playlistsToReturn = [makePlaylist()]
        let vm = PlaylistsViewModel(client: mock)
        await vm.load()
        #expect(vm.playlists.count == 1)
        #expect(vm.error == nil)
    }

    @Test func createPlaylistAppendsToList() async {
        let mock = MockAPIClient()
        let vm = PlaylistsViewModel(client: mock)
        await vm.createPlaylist(name: "New PL")
        #expect(vm.playlists.count == 1)
        #expect(vm.playlists.first?.name == "New PL")
    }

    @Test func deletePlaylistRemovesFromList() async {
        let pl = makePlaylist()
        let mock = MockAPIClient()
        mock.playlistsToReturn = [pl]
        let vm = PlaylistsViewModel(client: mock)
        await vm.load()
        await vm.deletePlaylist(pl)
        #expect(vm.playlists.isEmpty)
    }

    @Test func loadSetsErrorOnFailure() async {
        let mock = MockAPIClient()
        mock.errorToThrow = APIError.serverUnreachable
        let vm = PlaylistsViewModel(client: mock)
        await vm.load()
        #expect(vm.error != nil)
    }
}
