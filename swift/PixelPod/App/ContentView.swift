import SwiftUI

struct ContentView: View {
    @Environment(AudioPlayer.self) private var audioPlayer

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView {
                NavigationStack {
                    LibraryView()
                }
                .tabItem {
                    Label("Library", systemImage: "music.note.list")
                }

                NavigationStack {
                    SearchView()
                }
                .tabItem {
                    Label("Search", systemImage: "magnifyingglass")
                }

                NavigationStack {
                    PlaylistsView()
                }
                .tabItem {
                    Label("Playlists", systemImage: "music.note.tv")
                }

                NavigationStack {
                    SyncView()
                }
                .tabItem {
                    Label("Sync", systemImage: "arrow.triangle.2.circlepath")
                }

                NavigationStack {
                    SettingsView()
                }
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
            }

            if audioPlayer.currentTrack != nil {
                MiniPlayerView()
                    .padding(.bottom, 49) // tab bar height
            }
        }
    }
}
