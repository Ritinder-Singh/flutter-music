import SwiftUI

struct SyncView: View {
    @Environment(\.apiClient) private var client
    @State private var viewModel: SyncViewModel?

    var body: some View {
        Group {
            if let vm = viewModel {
                SyncContentView(vm: vm)
            } else {
                LoadingView()
            }
        }
        .navigationTitle("iPod Sync")
        .task {
            if viewModel == nil {
                let vm = SyncViewModel(client: client)
                viewModel = vm
                await vm.load()
            }
        }
    }
}

private struct SyncContentView: View {
    let vm: SyncViewModel

    var body: some View {
        List {
            // iPod status
            Section("Device") {
                if vm.status.ipodConnected {
                    Label("iPod Connected", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    if let mount = vm.status.ipodMount {
                        Text(mount).font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    Label("No iPod Detected", systemImage: "xmark.circle")
                        .foregroundStyle(.secondary)
                }
            }

            // Progress
            if vm.status.isRunning {
                Section("Sync Progress") {
                    VStack(alignment: .leading, spacing: 8) {
                        ProgressView(value: vm.status.progressPct / 100)
                        HStack {
                            Text("\(Int(vm.status.progressPct))%")
                            Spacer()
                            if let track = vm.status.currentTrack {
                                Text(track)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .font(.caption)
                    }
                    Button("Cancel Sync", role: .destructive) {
                        Task { await vm.cancelSync() }
                    }
                }
            }

            // Stats
            if vm.status.added > 0 || vm.status.skipped > 0 || vm.status.removed > 0 {
                Section("Last Sync") {
                    LabeledContent("Added", value: "\(vm.status.added)")
                    LabeledContent("Skipped", value: "\(vm.status.skipped)")
                    LabeledContent("Removed", value: "\(vm.status.removed)")
                }
            }

            // Errors
            if !vm.status.errors.isEmpty {
                Section("Errors") {
                    ForEach(vm.status.errors, id: \.self) { err in
                        Text(err).font(.caption).foregroundStyle(.red)
                    }
                }
            }

            // Actions
            if !vm.status.isRunning {
                Section {
                    Button("Sync All Playlists") {
                        Task { await vm.startSync() }
                    }
                    .disabled(!vm.status.ipodConnected)

                    Button("Dry Run") {
                        Task { await vm.startSync(dryRun: true) }
                    }
                    .disabled(!vm.status.ipodConnected)
                }
            }

            if let error = vm.error {
                Section {
                    Text(error).foregroundStyle(.red).font(.caption)
                }
            }

            // Navigation to Storage Dashboard
            Section {
                NavigationLink("Storage Dashboard") {
                    StorageDashboardView()
                }
            }
        }
        .refreshable { await vm.load() }
    }
}
