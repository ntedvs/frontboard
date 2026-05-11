import SwiftUI
import KeyboardShortcuts

struct SettingsView: View {
    @ObservedObject private var launchAtLogin = LaunchAtLogin.shared

    var body: some View {
        Form {
            Section {
                KeyboardShortcuts.Recorder("Remove background:", name: .removeBackground)
            } header: {
                Text("Shortcut")
            } footer: {
                Text("Press this anywhere to replace the image in your clipboard with a transparent-background version.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Toggle("Launch at login", isOn: $launchAtLogin.isEnabled)
            } header: {
                Text("General")
            }
        }
        .formStyle(.grouped)
        .frame(width: 420, height: 260)
    }
}
