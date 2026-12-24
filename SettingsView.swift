import SwiftUI

/// Global settings. Values are stored on the device with @AppStorage; add new keys here.
enum SettingsKey {
    static let username = "username"
}

/// App-wide settings and app info. To add a setting: add a key above, then a row below.
struct SettingsView: View {
    private static let maxUsernameLength = 20

    @AppStorage(SettingsKey.username) private var username = ""   // "" = not set, shown as "Me"
    @State private var editingUsername = false
    @State private var draft = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        draft = username
                        editingUsername = true
                    } label: {
                        LabeledContent("Username", value: username.isEmpty ? "Me" : username)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Edits your username")
                } header: {
                    Text("Profile")
                } footer: {
                    Text("Tap to change. Saved only on this device.")
                }

                Section("About") {
                    LabeledContent("Version", value: appVersion)
                }
            }
            .navigationTitle("Settings")
            .alert("Username", isPresented: $editingUsername) {
                TextField("Name", text: $draft)
                Button("Save") { saveUsername() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Up to \(Self.maxUsernameLength) characters. Leave blank to use \"Me\".")
            }
        }
    }

    private func saveUsername() {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        username = String(trimmed.prefix(Self.maxUsernameLength))
            .trimmingCharacters(in: .whitespaces)
    }

    /// "1.0 (1)": MARKETING_VERSION and CURRENT_PROJECT_VERSION from project.yml.
    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }
}
