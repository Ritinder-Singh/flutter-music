import SwiftUI

struct SearchView: View {
    @Environment(\.apiClient) private var client
    @State private var viewModel: SearchViewModel?

    var body: some View {
        Group {
            if let vm = viewModel {
                SearchContentView(vm: vm)
            } else {
                LoadingView()
            }
        }
        .navigationTitle("Search")
        .task {
            if viewModel == nil {
                viewModel = SearchViewModel(client: client)
            }
        }
    }
}

private struct SearchContentView: View {
    @Bindable var vm: SearchViewModel

    var body: some View {
        List {
            if vm.isSearching {
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
            } else if let error = vm.error {
                Text(error).foregroundStyle(.red).font(.caption)
            } else if !vm.query.isEmpty && vm.results.isEmpty {
                ContentUnavailableView.search(text: vm.query)
            } else {
                ForEach(vm.results) { track in
                    NavigationLink {
                        TrackDetailView(track: track)
                    } label: {
                        TrackRowView(track: track)
                    }
                }
            }
        }
        .searchable(text: $vm.query)
        .onChange(of: vm.query) { vm.search() }
    }
}
