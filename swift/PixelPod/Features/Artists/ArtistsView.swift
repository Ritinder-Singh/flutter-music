import SwiftUI

struct ArtistsView: View {
    @Environment(\.apiClient) private var client
    @State private var viewModel: ArtistsViewModel?

    var body: some View {
        Group {
            if let vm = viewModel {
                if vm.isLoading && vm.artists.isEmpty {
                    LoadingView()
                } else if let error = vm.error {
                    ErrorView(message: error) { Task { await vm.load() } }
                } else if vm.artists.isEmpty {
                    ContentUnavailableView("No Artists", systemImage: "person.2")
                } else {
                    List(vm.artists) { artist in
                        NavigationLink {
                            ArtistDetailView(artist: artist)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(artist.name).font(.body)
                                Text("\(artist.albumCount) albums · \(artist.trackCount) tracks")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .refreshable { await vm.load() }
                }
            }
        }
        .navigationTitle("Artists")
        .task {
            if viewModel == nil {
                let vm = ArtistsViewModel(client: client)
                viewModel = vm
                await vm.load()
            }
        }
    }
}
