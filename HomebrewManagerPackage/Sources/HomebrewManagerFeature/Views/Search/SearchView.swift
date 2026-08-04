import SwiftUI

struct SearchView: View {
    @Bindable var model: AppModel

    @State private var query = ""
    @State private var results: [SearchResult] = []
    @State private var isSearching = false
    @State private var errorMessage: String?
    @State private var pendingInstall: SearchResult?
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TextField("Search formulae and casks", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: query) { _, newValue in
                        scheduleSearch(newValue)
                    }
                if isSearching { LoadingOverlay() }
            }
            .padding(10)

            if let errorMessage {
                ErrorBanner(message: errorMessage) { self.errorMessage = nil }
                    .padding(.horizontal, 10)
            }

            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                EmptyStateView(
                    systemImage: "magnifyingglass",
                    title: "Search Homebrew",
                    message: "Find formulae and casks to install."
                )
            } else if !isSearching && results.isEmpty {
                EmptyStateView(
                    systemImage: "magnifyingglass",
                    title: "No results",
                    message: "Nothing matched “\(query)”."
                )
            } else {
                List(results) { result in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(result.name)
                                .fontWeight(.medium)
                            Text(result.kind.label)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Install…") {
                            pendingInstall = result
                        }
                        .disabled(model.logStore.isBusy)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .navigationTitle("Search")
        .sheet(item: $pendingInstall) { result in
            ConfirmCommandSheet(
                title: "Install \(result.name)?",
                message: "This will download and install the \(result.kind.label.lowercased()).",
                command: brewCommand(
                    ["install"] + (result.kind == .cask ? ["--cask"] : []) + [result.name]
                ),
                confirmLabel: "Install",
                isDestructive: false,
                onConfirm: {
                    pendingInstall = nil
                    Task { await install(result) }
                },
                onCancel: { pendingInstall = nil }
            )
        }
    }

    private func brewCommand(_ args: [String]) -> String {
        let brew = model.settings.resolvedBrewPath ?? "brew"
        return ([brew] + args).joined(separator: " ")
    }

    private func scheduleSearch(_ text: String) {
        searchTask?.cancel()
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            await performSearch(text)
        }
    }

    private func performSearch(_ text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            results = []
            return
        }
        isSearching = true
        errorMessage = nil
        defer { isSearching = false }
        do {
            results = try await model.brew.search(query: trimmed)
        } catch is CancellationError {
            // ignore
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func install(_ result: SearchResult) async {
        errorMessage = nil
        do {
            try await model.brew.install(name: result.name, kind: result.kind)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
