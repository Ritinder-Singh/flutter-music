import SwiftUI

struct PlaylistDetailView: View {
    let playlist: Playlist
    @Environment(\.apiClient) private var client
    @Environment(AudioPlayer.self) private var audioPlayer
    @State private var viewModel: PlaylistDetailViewModel?
    @State private var showAddTracks = false

    var body: some View {
        Group {
            if let vm = viewModel {
                if vm.isLoading && vm.tracks.isEmpty {
                    LoadingView()
                } else {
                    List {
                        if let error = vm.error {
                            Text(error).foregroundStyle(.red).font(.caption)
                        }
                        ForEach(vm.tracks) { track in
                            Button {
                                if let url = client.streamURL(for: track.id) {
                                    audioPlayer.play(track: track, streamURL: url)
                                }
                            } label: {
                                TrackRowView(track: track)
                            }
                            .foregroundStyle(.primary)
                            .swipeActions {
                                Button(role: .destructive) {
                                    Task { await vm.removeTrack(track) }
                                } label: {
                                    Label("Remove", systemImage: "minus.circle")
                                }
                            }
                        }
                    }
                    .refreshable { await vm.load() }
                }
            }
        }
        .navigationTitle(playlist.name)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showAddTracks = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAddTracks) {
            if let vm = viewModel {
                AddTracksSheet(vm: vm, isPresented: $showAddTracks)
            }
        }
        .task {
            if viewModel == nil {
                let vm = PlaylistDetailViewModel(playlist: playlist, client: client)
                viewModel = vm
                await vm.load()
            }
        }
    }
}

private struct AddTracksSheet: View {
    let vm: PlaylistDetailViewModel
    @Binding var isPresented: Bool

    var body: some View {
        NavigationStack {
            List(vm.allLibraryTracks) { track in
                Button {
                    Task {
                        await vm.addTrack(track)
                        isPresented = false
                    }
                } label: {
                    TrackRowView(track: track)
                }
                .foregroundStyle(.primary)
            }
            .navigationTitle("Add Track")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { isPresented = false } }
            }
        }
    }
}
