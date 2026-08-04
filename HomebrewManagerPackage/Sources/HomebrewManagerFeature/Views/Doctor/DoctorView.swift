import SwiftUI

struct DoctorView: View {
    @Bindable var model: AppModel

    @State private var versionText = ""
    @State private var doctorText = ""
    @State private var configText = ""
    @State private var isLoading = false
    @State private var errorMessage: String?

    private var warnings: [String] {
        doctorText
            .split(whereSeparator: \.isNewline)
            .map(String.init)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .filter {
                $0.hasPrefix("Warning:")
                    || $0.hasPrefix("Error:")
                    || $0.hasPrefix("- ")
                    || $0.lowercased().contains("warning")
            }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Run Doctor") {
                    Task { await runDoctor() }
                }
                .disabled(isLoading || model.logStore.isBusy)
                Button("Refresh Version / Config") {
                    Task { await loadMeta() }
                }
                .disabled(isLoading || model.logStore.isBusy)
                Spacer()
                if isLoading { LoadingOverlay() }
            }
            .padding(10)

            if let errorMessage {
                ErrorBanner(message: errorMessage) { self.errorMessage = nil }
                    .padding(.horizontal, 10)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    group(title: "Version") {
                        Text(versionText.isEmpty ? "Not loaded yet." : versionText)
                            .font(.system(.body, design: .monospaced))
                            .textSelection(.enabled)
                    }

                    group(title: "Warnings") {
                        if warnings.isEmpty {
                            Text(doctorText.isEmpty ? "Run Doctor to check your Homebrew installation." : "No obvious warnings parsed. See full output below / in the console.")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(warnings, id: \.self) { warning in
                                Text(warning)
                                    .font(.callout)
                                    .padding(8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(.yellow.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                            }
                        }
                    }

                    group(title: "Doctor output") {
                        Text(doctorText.isEmpty ? "—" : doctorText)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    group(title: "Config") {
                        Text(configText.isEmpty ? "—" : configText)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .navigationTitle("Doctor")
        .task { await loadMeta() }
    }

    private func group<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            content()
        }
    }

    private func loadMeta() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            async let v = model.brew.version()
            async let c = model.brew.config()
            versionText = try await v
            configText = try await c
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func runDoctor() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            doctorText = try await model.brew.doctor()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
