import SwiftUI

struct TapsView: View {
    @Bindable var model: AppModel

    @State private var taps: [BrewTap] = []
    @State private var newTap = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var pendingUntap: BrewTap?
    @State private var pendingAdd = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TextField("user/repo", text: $newTap)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 280)
                Button("Add Tap…") {
                    pendingAdd = true
                }
                .disabled(newTap.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.logStore.isBusy)

                Spacer()
                if isLoading { LoadingOverlay() }
                Button {
                    Task { await reload() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(isLoading || model.logStore.isBusy)
            }
            .padding(10)

            if let errorMessage {
                ErrorBanner(message: errorMessage) { self.errorMessage = nil }
                    .padding(.horizontal, 10)
            }

            if !isLoading && taps.isEmpty {
                EmptyStateView(systemImage: "point.3.connected.trianglepath.dotted", title: "No taps")
            } else {
                List(taps) { tap in
                    HStack {
                        Text(tap.name)
                            .font(.body.monospaced())
                        Spacer()
                        Button("Untap…", role: .destructive) {
                            pendingUntap = tap
                        }
                        .disabled(model.logStore.isBusy)
                    }
                }
            }
        }
        .navigationTitle("Taps")
        .task { await reload() }
        .sheet(item: $pendingUntap) { tap in
            ConfirmCommandSheet(
                title: "Untap \(tap.name)?",
                message: "Formulae from this tap will no longer be available until you tap it again.",
                command: brewCommand(["untap", tap.name]),
                confirmLabel: "Untap",
                isDestructive: true,
                onConfirm: {
                    pendingUntap = nil
                    Task { await untap(tap) }
                },
                onCancel: { pendingUntap = nil }
            )
        }
        .sheet(isPresented: $pendingAdd) {
            let name = newTap.trimmingCharacters(in: .whitespacesAndNewlines)
            ConfirmCommandSheet(
                title: "Add tap \(name)?",
                message: "Clones the tap repository and makes its formulae/casks available.",
                command: brewCommand(["tap", name]),
                confirmLabel: "Tap",
                isDestructive: false,
                onConfirm: {
                    pendingAdd = false
                    Task { await addTap(name) }
                },
                onCancel: { pendingAdd = false }
            )
        }
    }

    private func brewCommand(_ args: [String]) -> String {
        let brew = model.settings.resolvedBrewPath ?? "brew"
        return ([brew] + args).joined(separator: " ")
    }

    private func reload() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            taps = try await model.brew.listTaps()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func addTap(_ name: String) async {
        errorMessage = nil
        do {
            try await model.brew.tap(name)
            newTap = ""
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func untap(_ tap: BrewTap) async {
        errorMessage = nil
        do {
            try await model.brew.untap(tap.name)
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
