import SwiftUI

struct LibraryView: View {
    @Environment(\.apiClient) private var client
    @State private var viewModel: LibraryViewModel?

    var body: some View {
        Group {
            if let vm = viewModel {
                LibraryContentView(vm: vm)
            } else {
                ProgressView()
            }
        }
        .navigationTitle("Library")
        .toolbar {
            if let vm = viewModel {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        ForEach(SortOrder.allCases) { order in
                            Button(order.label) {
                                Task { await vm.changeSortOrder(order) }
                            }
                        }
                    } label: {
                        Label("Sort", systemImage: "arrow.up.arrow.down")
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    NavigationLink {
                        UploadView()
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        }
        .task {
            if viewModel == nil {
                let vm = LibraryViewModel(client: client)
                viewModel = vm
                await vm.load()
            }
        }
    }
}

private struct LibraryContentView: View {
    @Bindable var vm: LibraryViewModel

    var body: some View {
        Group {
            if vm.isLoading && vm.tracks.isEmpty {
                LoadingView()
            } else if let error = vm.error {
                ErrorView(message: error) {
                    Task { await vm.load() }
                }
            } else if vm.tracks.isEmpty {
                ContentUnavailableView("No Tracks", systemImage: "music.note", description: Text("Your library is empty. Upload tracks or check your server."))
            } else {
                List(vm.tracks) { track in
                    NavigationLink {
                        TrackDetailView(track: track)
                    } label: {
                        TrackRowView(track: track)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            Task { await vm.deleteTrack(track) }
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
                .refreshable { await vm.refresh() }
            }
        }
    }
}
