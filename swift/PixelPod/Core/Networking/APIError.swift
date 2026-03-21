import Foundation

enum APIError: LocalizedError {
    case badURL(String)
    case networkError(Error)
    case httpError(statusCode: Int, body: String)
    case decodingError(Error)
    case uploadError(String)
    case serverUnreachable

    var errorDescription: String? {
        switch self {
        case .badURL(let path):
            return "Invalid URL: \(path)"
        case .networkError(let err):
            return "Network error: \(err.localizedDescription)"
        case .httpError(let code, let body):
            return "Server returned \(code): \(body)"
        case .decodingError(let err):
            return "Response decoding failed: \(err.localizedDescription)"
        case .uploadError(let msg):
            return "Upload failed: \(msg)"
        case .serverUnreachable:
            return "PixelPod server is unreachable. Check your server URL in Settings."
        }
    }
}
