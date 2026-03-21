import SwiftUI

struct OnboardingView: View {
    @Environment(AppSettings.self) private var settings
    @State private var serverURL = ""
    @State private var isValidating = false
    @State private var validationError: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                VStack(spacing: 12) {
                    Image(systemName: "headphones.circle.fill")
                        .font(.system(size: 80))
                        .foregroundStyle(.tint)
                    Text("PixelPod")
                        .font(.largeTitle.bold())
                    Text("Your iPod companion")
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("PixelPod Server URL")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("http://192.168.1.100:8000", text: $serverURL)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    if let error = validationError {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
                .padding(.horizontal, 32)

                Button(action: connect) {
                    Group {
                        if isValidating {
                            ProgressView()
                        } else {
                            Text("Connect")
                                .fontWeight(.semibold)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal, 32)
                .disabled(serverURL.isEmpty || isValidating)

                Spacer()
            }
            .navigationTitle("")
            .navigationBarHidden(true)
        }
    }

    private func connect() {
        isValidating = true
        validationError = nil
        let url = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)

        Task {
            do {
                let client = try APIClient(serverURL: url)
                _ = try await client.getTracks()
                settings.serverURL = url
                settings.hasCompletedOnboarding = true
            } catch APIError.serverUnreachable {
                validationError = "Server unreachable. Check the URL and try again."
            } catch {
                validationError = error.localizedDescription
            }
            isValidating = false
        }
    }
}
