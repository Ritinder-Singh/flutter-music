import Testing
import Foundation
@testable import PixelPod

@MainActor
struct UploadViewModelTests {
    private func makeTrack() -> Track {
        Track(id: "u1", title: "Uploaded", artist: "Artist", album: "Album",
              duration: 180, filePath: "/music/uploaded.mp3", format: "mp3",
              trackNumber: nil, year: nil, isrc: nil)
    }

    @Test func uploadSuccessSetsUploadedTrack() async {
        let track = makeTrack()
        let mock = MockAPIClient()
        mock.uploadedTrackToReturn = track
        let vm = UploadViewModel(client: mock)
        let url = URL(fileURLWithPath: "/tmp/test.mp3")
        await vm.upload(fileURL: url)
        #expect(vm.uploadedTrack?.id == track.id)
        #expect(vm.error == nil)
        #expect(!vm.isUploading)
    }

    @Test func uploadFailureSetsError() async {
        let mock = MockAPIClient()
        mock.errorToThrow = APIError.httpError(statusCode: 415, body: "Unsupported type")
        let vm = UploadViewModel(client: mock)
        await vm.upload(fileURL: URL(fileURLWithPath: "/tmp/test.txt"))
        #expect(vm.uploadedTrack == nil)
        #expect(vm.error != nil)
    }
}
