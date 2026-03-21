import SwiftUI
import UniformTypeIdentifiers

struct UploadView: View {
    @Environment(\.apiClient) private var client
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: UploadViewModel?
    @State private var showFilePicker = false
    @State private var selectedURL: URL?

    private let audioTypes: [UTType] = [
        .mp3, .aiff, .wav,
        UTType("public.mpeg-4-audio") ?? .audio,
        UTType("org.xiph.flac") ?? .audio,
        .audio,
    ]

    var body: some View {
        Group {
            if let vm = viewModel {
                VStack(spacing: 24) {
                    Spacer()

                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 72))
                        .foregroundStyle(.tint)

                    Text("Upload a Track")
                        .font(.title2.bold())

                    Text("Select an audio file from your iPhone to upload to the PixelPod library.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 32)

                    if let track = vm.uploadedTrack {
                        VStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                                .font(.title)
                            Text("Uploaded: \(track.title)")
                                .font(.subheadline)
                            Text(track.artist)
                                .foregroundStyle(.secondary)
                                .font(.caption)
                        }
                        .padding()
                        .background(.green.opacity(0.1))
                        .cornerRadius(12)
                    }

                    if let error = vm.error {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }

                    if vm.isUploading {
                        ProgressView("Uploading…")
                    } else {
                        Button("Select File") { showFilePicker = true }
                            .buttonStyle(.borderedProminent)
                    }

                    Spacer()
                }
            }
        }
        .navigationTitle("Upload")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $showFilePicker, allowedContentTypes: audioTypes) { result in
            if let url = try? result.get(), let vm = viewModel {
                Task { await vm.upload(fileURL: url) }
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = UploadViewModel(client: client)
            }
        }
    }
}
