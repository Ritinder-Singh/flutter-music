import SwiftUI

struct AlbumsView: View {
    @Environment(\.apiClient) private var client
    @State private var viewModel: AlbumsViewModel?

    var body: some View {
        Group {
            if let vm = viewModel {
                if vm.isLoading && vm.albums.isEmpty {
                    LoadingView()
                } else if let error = vm.error {
                    ErrorView(message: error) { Task { await vm.load() } }
                } else if vm.albums.isEmpty {
                    ContentUnavailableView("No Albums", systemImage: "square.stack.3d.up")
                } else {
                    List(vm.albums) { album in
                        NavigationLink {
                            AlbumDetailView(album: album)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(album.name).font(.body)
                                Text(album.artist).font(.subheadline).foregroundStyle(.secondary)
                                Text("\(album.trackCount) tracks")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .refreshable { await vm.load() }
                }
            }
        }
        .navigationTitle("Albums")
        .task {
            if viewModel == nil {
                let vm = AlbumsViewModel(client: client)
                viewModel = vm
                await vm.load()
            }
        }
    }
}
