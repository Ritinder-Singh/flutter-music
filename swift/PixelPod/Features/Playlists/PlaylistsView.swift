import SwiftUI

struct PlaylistsView: View {
    @Environment(\.apiClient) private var client
    @State private var viewModel: PlaylistsViewModel?
    @State private var showCreateSheet = false

    var body: some View {
        Group {
            if let vm = viewModel {
                if vm.isLoading && vm.playlists.isEmpty {
                    LoadingView()
                } else if let error = vm.error {
                    ErrorView(message: error) { Task { await vm.load() } }
                } else if vm.playlists.isEmpty {
                    ContentUnavailableView("No Playlists", systemImage: "music.note.list", description: Text("Tap + to create a playlist."))
                } else {
                    List(vm.playlists) { playlist in
                        NavigationLink {
                            PlaylistDetailView(playlist: playlist)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(playlist.name).font(.body)
                                Text("\(playlist.trackIds.count) tracks").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                Task { await vm.deletePlaylist(playlist) }
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                    .refreshable { await vm.load() }
                }
            } else {
                LoadingView()
            }
        }
        .navigationTitle("Playlists")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showCreateSheet = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showCreateSheet) {
            if let vm = viewModel {
                CreatePlaylistSheet(vm: vm, isPresented: $showCreateSheet)
            }
        }
        .task {
            if viewModel == nil {
                let vm = PlaylistsViewModel(client: client)
                viewModel = vm
                await vm.load()
            }
        }
    }
}

private struct CreatePlaylistSheet: View {
    let vm: PlaylistsViewModel
    @Binding var isPresented: Bool
    @State private var name = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Playlist Name", text: $name)
            }
            .navigationTitle("New Playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { isPresented = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        Task {
                            await vm.createPlaylist(name: name)
                            isPresented = false
                        }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
