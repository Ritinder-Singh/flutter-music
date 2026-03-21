import SwiftUI

struct TrackDetailView: View {
    let track: Track
    @Environment(\.apiClient) private var client
    @Environment(AudioPlayer.self) private var audioPlayer
    @Environment(\.dismiss) private var dismiss

    @State private var viewModel: TrackDetailViewModel?
    @State private var showDeleteConfirm = false

    var body: some View {
        Group {
            if let vm = viewModel {
                Form {
                    Section("Album Art") {
                        HStack {
                            Spacer()
                            AlbumArtView(url: client.artURL(for: track.id))
                                .frame(width: 180, height: 180)
                                .cornerRadius(12)
                            Spacer()
                        }
                        .listRowBackground(Color.clear)
                    }

                    Section("Metadata") {
                        LabeledContent("Title") {
                            TextField("Title", text: $vm.title)
                                .multilineTextAlignment(.trailing)
                        }
                        LabeledContent("Artist") {
                            TextField("Artist", text: $vm.artist)
                                .multilineTextAlignment(.trailing)
                        }
                        LabeledContent("Album") {
                            TextField("Album", text: $vm.album)
                                .multilineTextAlignment(.trailing)
                        }
                        LabeledContent("Year") {
                            TextField("Year", text: $vm.year)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                        }
                    }

                    Section("Info") {
                        LabeledContent("Duration", value: track.durationFormatted)
                        LabeledContent("Format", value: track.format.uppercased())
                        if let isrc = track.isrc {
                            LabeledContent("ISRC", value: isrc)
                        }
                    }

                    Section {
                        Button("Play") {
                            if let url = client.streamURL(for: track.id) {
                                audioPlayer.play(track: track, streamURL: url)
                            }
                        }
                    }

                    Section {
                        Button("Delete Track", role: .destructive) {
                            showDeleteConfirm = true
                        }
                    }

                    if let error = vm.saveError {
                        Section {
                            Text(error)
                                .foregroundStyle(.red)
                                .font(.caption)
                        }
                    }
                }
                .navigationTitle(track.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        if vm.isSaving {
                            ProgressView()
                        } else {
                            Button("Save") {
                                Task { await vm.saveMetadata() }
                            }
                            .disabled(!vm.hasChanges)
                        }
                    }
                }
                .confirmationDialog("Delete "\(track.title)"?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                    Button("Delete", role: .destructive) {
                        Task {
                            await vm.deleteTrack()
                            if vm.didDelete { dismiss() }
                        }
                    }
                }
                .onChange(of: vm.didDelete) {
                    if vm.didDelete { dismiss() }
                }
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = TrackDetailViewModel(track: track, client: client)
            }
        }
    }
}
