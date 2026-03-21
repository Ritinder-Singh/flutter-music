import Foundation
import Observation

@Observable
@MainActor
final class SyncViewModel {
    var status = SyncStatus()
    var isLoading = false
    var error: String?

    private let client: any APIClientProtocol
    private var pollTask: Task<Void, Never>?

    init(client: any APIClientProtocol) {
        self.client = client
    }

    func load() async {
        isLoading = true
        error = nil
        do {
            status = try await client.getSyncStatus()
            if status.isRunning { startPolling() }
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }

    func startSync(playlistIds: [String]? = nil, dryRun: Bool = false) async {
        error = nil
        do {
            try await client.startSync(playlistIds: playlistIds, dryRun: dryRun)
            startPolling()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func cancelSync() async {
        do {
            try await client.cancelSync()
            stopPolling()
            status = SyncStatus(status: "idle")
        } catch {
            self.error = error.localizedDescription
        }
    }

    func startPolling() {
        stopPolling()
        pollTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                do {
                    let s = try await client.getSyncStatus()
                    status = s
                    if s.isDone {
                        stopPolling()
                        return
                    }
                } catch {
                    stopPolling()
                    return
                }
            }
        }
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }
}
