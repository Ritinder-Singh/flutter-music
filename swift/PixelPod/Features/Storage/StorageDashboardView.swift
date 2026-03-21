import SwiftUI

struct StorageDashboardView: View {
    @Environment(\.apiClient) private var client
    @State private var info: StorageInfo?
    @State private var isLoading = true
    @State private var error: String?

    var body: some View {
        Group {
            if isLoading {
                LoadingView()
            } else if let error {
                ErrorView(message: error) { Task { await load() } }
            } else if let info {
                List {
                    Section("Pi Server") {
                        StorageRow(label: "Total", bytes: info.piTotalBytes)
                        StorageRow(label: "Used", bytes: info.piUsedBytes)
                        StorageRow(label: "Free", bytes: info.piFreeBytes)
                        LabeledContent("Usage") {
                            let pct = Int(Double(info.piUsedBytes) / Double(info.piTotalBytes) * 100)
                            ProgressView(value: Double(info.piUsedBytes), total: Double(info.piTotalBytes))
                                .frame(width: 100)
                            Text("\(pct)%").font(.caption).foregroundStyle(.secondary)
                        }
                    }

                    Section("Music Library") {
                        StorageRow(label: "Library Size", bytes: info.librarySizeBytes)
                        LabeledContent("Tracks", value: "\(info.trackCount)")
                        ForEach(info.byFormat.sorted(by: { $0.value > $1.value }), id: \.key) { fmt, count in
                            LabeledContent(fmt.uppercased(), value: "\(count) tracks")
                        }
                    }

                    if info.ipodConnected {
                        Section("iPod") {
                            Label("Connected", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            if let total = info.ipodTotalBytes {
                                StorageRow(label: "Total", bytes: total)
                            }
                            if let free = info.ipodFreeBytes {
                                StorageRow(label: "Free", bytes: free)
                            }
                        }
                    } else {
                        Section("iPod") {
                            Label("Not connected", systemImage: "xmark.circle")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .refreshable { await load() }
            }
        }
        .navigationTitle("Storage")
        .task { await load() }
    }

    private func load() async {
        isLoading = true
        error = nil
        do {
            info = try await client.getStorage()
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }
}

private struct StorageRow: View {
    let label: String
    let bytes: Int

    var body: some View {
        LabeledContent(label, value: bytes.formatted(.byteCount(style: .file)))
    }
}
