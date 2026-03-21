import SwiftUI

struct ImportView: View {
    @Environment(\.apiClient) private var client
    @State private var viewModel: ImportViewModel?

    var body: some View {
        Group {
            if let vm = viewModel {
                ImportContentView(vm: vm)
            } else {
                LoadingView()
            }
        }
        .navigationTitle("Import Music")
        .task {
            if viewModel == nil {
                let vm = ImportViewModel(client: client)
                viewModel = vm
                await vm.loadQueue()
            }
        }
    }
}

private struct ImportContentView: View {
    @Bindable var vm: ImportViewModel

    var body: some View {
        List {
            Section("Paste URL") {
                TextField("Spotify / YouTube Music / Apple Music URL", text: $vm.urlInput)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                Button(action: { Task { await vm.submitImport() } }) {
                    if vm.isSubmitting {
                        ProgressView()
                    } else {
                        Label("Import", systemImage: "arrow.down.circle")
                    }
                }
                .disabled(vm.urlInput.isEmpty || vm.isSubmitting)
            }

            if let error = vm.error {
                Section {
                    Text(error).foregroundStyle(.red).font(.caption)
                }
            }

            if let resp = vm.queueResponse, !resp.jobs.isEmpty {
                Section("Import Queue") {
                    ForEach(resp.jobs) { job in
                        JobRowView(job: job, vm: vm)
                    }
                }
            }
        }
        .refreshable { await vm.loadQueue() }
    }
}

private struct JobRowView: View {
    let job: ImportJob
    let vm: ImportViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(job.playlistName).font(.body.bold()).lineLimit(1)
                Spacer()
                StatusBadge(status: job.status.rawValue)
            }
            Text(job.service.replacingOccurrences(of: "_", with: " ").capitalized)
                .font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 12) {
                Label("\(job.confirmedCount)", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                Label("\(job.needsReviewCount)", systemImage: "exclamationmark.circle.fill").foregroundStyle(.orange)
                Label("\(job.failedCount)", systemImage: "xmark.circle.fill").foregroundStyle(.red)
                Label("\(job.pendingCount) pending", systemImage: "clock").foregroundStyle(.secondary)
            }
            .font(.caption)

            // Review queue items
            let reviewItems = job.items.filter { $0.status == .needsReview }
            if !reviewItems.isEmpty {
                ForEach(reviewItems) { item in
                    ReviewItemRow(item: item, jobId: job.id, vm: vm)
                }
            }

            if job.status == .running {
                Button("Cancel") { Task { await vm.cancelJob(job.id) } }
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct ReviewItemRow: View {
    let item: DownloadItem
    let jobId: String
    let vm: ImportViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                VStack(alignment: .leading) {
                    Text(item.title).font(.caption.bold()).lineLimit(1)
                    Text(item.artist).font(.caption2).foregroundStyle(.secondary)
                    if let score = item.confidenceScore {
                        Text("Confidence: \(Int(score * 100))%").font(.caption2).foregroundStyle(.orange)
                    }
                }
                Spacer()
                HStack(spacing: 8) {
                    Button("Accept") {
                        Task { await vm.reviewItem(jobId: jobId, itemId: item.id, accept: true) }
                    }
                    .buttonStyle(.borderedProminent).controlSize(.mini).tint(.green)

                    Button("Reject") {
                        Task { await vm.reviewItem(jobId: jobId, itemId: item.id, accept: false) }
                    }
                    .buttonStyle(.bordered).controlSize(.mini).tint(.red)
                }
            }
        }
        .padding(.vertical, 2)
        .padding(.leading, 8)
        .overlay(alignment: .leading) {
            Rectangle().fill(.orange).frame(width: 2)
        }
    }
}

private struct StatusBadge: View {
    let status: String

    var color: Color {
        switch status {
        case "running": return .blue
        case "completed": return .green
        case "failed": return .red
        case "cancelled": return .secondary
        default: return .orange
        }
    }

    var body: some View {
        Text(status.capitalized)
            .font(.caption2.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.15))
            .foregroundStyle(color)
            .cornerRadius(4)
    }
}
