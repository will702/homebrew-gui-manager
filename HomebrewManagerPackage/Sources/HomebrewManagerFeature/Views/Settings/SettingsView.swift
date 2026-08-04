import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        @Bindable var settings = model.settings
        Form {
            Section("Homebrew") {
                TextField("Custom brew path (optional)", text: $settings.customBrewPath)
                    .textFieldStyle(.roundedBorder)

                LabeledContent("Resolved path") {
                    Text(settings.resolvedBrewPath ?? "Not found")
                        .foregroundStyle(settings.resolvedBrewPath == nil ? .red : .secondary)
                        .textSelection(.enabled)
                }

                Text("Leave blank to auto-detect `/opt/homebrew/bin/brew` or `/usr/local/bin/brew`.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Link("Install Homebrew (brew.sh)", destination: URL(string: "https://brew.sh")!)
            }

            Section("About") {
                LabeledContent("App", value: "Homebrew Manager")
                LabeledContent("Notes") {
                    Text("This app shells out to the brew CLI. App Sandbox is disabled because Homebrew needs full filesystem and process access. Mac App Store distribution is not supported in v1.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
        .navigationTitle("Settings")
    }
}
