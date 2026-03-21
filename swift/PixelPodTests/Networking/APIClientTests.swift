import Testing
@testable import PixelPod

struct APIClientTests {
    @Test func initWithValidURLSucceeds() throws {
        #expect(throws: Never.self) {
            _ = try APIClient(serverURL: "http://192.168.1.100:8000")
        }
    }

    @Test func initWithInvalidURLThrows() {
        #expect(throws: APIError.self) {
            _ = try APIClient(serverURL: "not a url !!!")
        }
    }

    @Test func artURLReturnsCorrectPath() throws {
        let client = try APIClient(serverURL: "http://192.168.1.100:8000")
        let url = client.artURL(for: "abc123")
        #expect(url?.absoluteString == "http://192.168.1.100:8000/library/track/abc123/art")
    }

    @Test func streamURLReturnsCorrectPath() throws {
        let client = try APIClient(serverURL: "http://192.168.1.100:8000")
        let url = client.streamURL(for: "abc123")
        #expect(url?.absoluteString == "http://192.168.1.100:8000/library/track/abc123/stream")
    }
}
