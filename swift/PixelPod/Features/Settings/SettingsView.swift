import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.apiClient) private var client
    @State private var editableURL = ""
    @State private var authStatus: AuthStatus?
    @State private var isFetchingAuthURL = false
    @State private var connectError: String?
    @State private var showResetConfirm = false

    var body: some View {
        @Bindable var settings = settings

        List {
            Section("Server") {
                LabeledContent("URL") {
                    TextField("http://192.168.1.100:8000", text: $editableURL)
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
                Button("Save URL") {
                    settings.serverURL = editableURL
                }
                .disabled(editableURL == settings.serverURL || editableURL.isEmpty)
            }

            Section("Streaming Services") {
                if let status = authStatus {
                    HStack {
                        Label("Spotify", systemImage: "music.note.list")
                        Spacer()
                        if status.spotifyConnected {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                            Text("Connected").foregroundStyle(.secondary).font(.subheadline)
                        } else {
                            Button("Connect") { connectSpotify() }
                                .buttonStyle(.borderless)
                            if isFetchingAuthURL { ProgressView().scaleEffect(0.7) }
                        }
                    }
                    if let connectError {
                        Text(connectError).font(.caption).foregroundStyle(.red)
                    }
                    HStack {
                        Label("YouTube Music", systemImage: "play.rectangle")
                        Spacer()
                        if status.youtubeCookiesPresent {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                            Text("Cookies present").foregroundStyle(.secondary).font(.subheadline)
                        } else {
                            Text("No cookies").foregroundStyle(.secondary).font(.subheadline)
                        }
                    }
                }

                NavigationLink("Import from Streaming Service") {
                    ImportView()
                }
            }

            Section("Browse") {
                NavigationLink("Albums") {
                    AlbumsView()
                }
                NavigationLink("Artists") {
                    ArtistsView()
                }
            }

            Section("About") {
                LabeledContent("Version", value: "0.2.0")
                LabeledContent("Backend", value: "FastAPI + Pi")
            }

            Section {
                Button("Reset & Re-onboard", role: .destructive) {
                    showResetConfirm = true
                }
            }
        }
        .navigationTitle("Settings")
        .confirmationDialog("Reset PixelPod?", isPresented: $showResetConfirm) {
            Button("Reset", role: .destructive) {
                settings.serverURL = ""
                settings.hasCompletedOnboarding = false
            }
        }
        .task {
            editableURL = settings.serverURL
            authStatus = try? await client.getAuthStatus()
        }
    }

    private func connectSpotify() {
        isFetchingAuthURL = true
        connectError = nil
        Task {
            do {
                let url = try await client.getSpotifyAuthURL()
                if let openURL = URL(string: url) {
                    await UIApplication.shared.open(openURL)
                }
            } catch {
                connectError = error.localizedDescription
            }
            isFetchingAuthURL = false
        }
    }
}
