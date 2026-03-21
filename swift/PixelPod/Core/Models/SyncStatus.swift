import Foundation

struct SyncStatus: Codable {
    let status: String
    let ipodConnected: Bool
    let ipodMount: String?
    let progressPct: Double
    let currentTrack: String?
    let added: Int
    let skipped: Int
    let removed: Int
    let errors: [String]

    var isRunning: Bool { status == "running" || status == "starting" }
    var isDone: Bool { status == "idle" || status == "completed" || status == "error" || status == "cancelled" }

    init(
        status: String = "idle",
        ipodConnected: Bool = false,
        ipodMount: String? = nil,
        progressPct: Double = 0,
        currentTrack: String? = nil,
        added: Int = 0,
        skipped: Int = 0,
        removed: Int = 0,
        errors: [String] = []
    ) {
        self.status = status
        self.ipodConnected = ipodConnected
        self.ipodMount = ipodMount
        self.progressPct = progressPct
        self.currentTrack = currentTrack
        self.added = added
        self.skipped = skipped
        self.removed = removed
        self.errors = errors
    }
}
