import Foundation
import Observation

@Observable
@MainActor
final class ImportViewModel {
    var urlInput = ""
    var queueResponse: ImportQueueResponse?
    var isSubmitting = false
    var isLoadingQueue = false
    var error: String?

    private let client: any APIClientProtocol
    private var pollTask: Task<Void, Never>?

    init(client: any APIClientProtocol) {
        self.client = client
    }

    func loadQueue() async {
        isLoadingQueue = true
        error = nil
        do {
            queueResponse = try await client.getImportQueue()
            let hasActive = queueResponse?.jobs.contains { $0.status == .running } ?? false
            if hasActive { startPolling() }
        } catch {
            self.error = error.localizedDescription
        }
        isLoadingQueue = false
    }

    func submitImport() async {
        let url = urlInput.trimmingCharacters(in: .whitespaces)
        guard !url.isEmpty else { return }
        isSubmitting = true
        error = nil
        do {
            _ = try await client.importPlaylist(url: url)
            urlInput = ""
        } catch {
            self.error = error.localizedDescription
        }
        // Always reload queue regardless of decode result — server accepted the job
        await loadQueue()
        startPolling()
        isSubmitting = false
    }

    func cancelJob(_ jobId: String) async {
        do {
            try await client.cancelImport(jobId: jobId)
            await loadQueue()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func reviewItem(jobId: String, itemId: String, accept: Bool) async {
        do {
            try await client.reviewDownload(jobId: jobId, itemId: itemId, accept: accept)
            await loadQueue()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func startPolling() {
        stopPolling()
        pollTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                do {
                    let resp = try await client.getImportQueue()
                    queueResponse = resp
                    let hasActive = resp.jobs.contains { $0.status == .running }
                    if !hasActive { stopPolling() }
                } catch {
                    stopPolling()
                }
            }
        }
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }
}
