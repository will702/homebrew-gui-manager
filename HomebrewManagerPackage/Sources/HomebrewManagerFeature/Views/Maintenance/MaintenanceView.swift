import SwiftUI

struct MaintenanceView: View {
    @Bindable var model: AppModel

    @State private var leaves: [String] = []
    @State private var autoremoveCandidates: [String] = []
    @State private var cleanupPreview = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var pending: PendingMaintenance?

    enum PendingMaintenance: Identifiable {
        case autoremove
        case cleanup(pruneAll: Bool)

        var id: String {
            switch self {
            case .autoremove: "autoremove"
            case .cleanup(let prune): "cleanup-\(prune)"
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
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

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    section(title: "Leaves (top-level installs)", subtitle: "Formulae installed on request that nothing else depends on.") {
                        if leaves.isEmpty {
                            Text("No leaves found.")
                                .foregroundStyle(.secondary)
                        } else {
                            FlowList(items: leaves)
                        }
                    }

                    section(title: "Autoremove", subtitle: "Packages that would be removed by brew autoremove.") {
                        if autoremoveCandidates.isEmpty {
                            Text("Nothing to autoremove.")
                                .foregroundStyle(.secondary)
                        } else {
                            FlowList(items: autoremoveCandidates)
                        }
                        Button("Autoremove…", role: .destructive) {
                            pending = .autoremove
                        }
                        .disabled(autoremoveCandidates.isEmpty || model.logStore.isBusy)
                    }

                    section(title: "Cleanup", subtitle: "Remove old versions and cache. Preview is from brew cleanup -n.") {
                        if cleanupPreview.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text("Nothing to clean up (or dry-run returned no output).")
                                .foregroundStyle(.secondary)
                        } else {
                            Text(cleanupPreview)
                                .font(.system(.caption, design: .monospaced))
                                .textSelection(.enabled)
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
                        }
                        HStack {
                            Button("Cleanup…") {
                                pending = .cleanup(pruneAll: false)
                            }
                            .disabled(model.logStore.isBusy)
                            Button("Cleanup --prune=all…", role: .destructive) {
                                pending = .cleanup(pruneAll: true)
                            }
                            .disabled(model.logStore.isBusy)
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .navigationTitle("Leaves & Cleanup")
        .task { await reload() }
        .sheet(item: $pending) { item in
            switch item {
            case .autoremove:
                ConfirmCommandSheet(
                    title: "Run brew autoremove?",
                    message: autoremoveCandidates.isEmpty
                        ? "Removes unused dependencies."
                        : "Will remove: \(autoremoveCandidates.joined(separator: ", "))",
                    command: brewCommand(["autoremove"]),
                    confirmLabel: "Autoremove",
                    isDestructive: true,
                    onConfirm: {
                        pending = nil
                        Task { await runAutoremove() }
                    },
                    onCancel: { pending = nil }
                )
            case .cleanup(let pruneAll):
                ConfirmCommandSheet(
                    title: pruneAll ? "Cleanup with --prune=all?" : "Run brew cleanup?",
                    message: pruneAll
                        ? "Removes all cached downloads older than now, plus old versions."
                        : "Removes outdated downloads and old package versions.",
                    command: brewCommand(pruneAll ? ["cleanup", "--prune=all"] : ["cleanup"]),
                    confirmLabel: "Cleanup",
                    isDestructive: true,
                    onConfirm: {
                        pending = nil
                        Task { await runCleanup(pruneAll: pruneAll) }
                    },
                    onCancel: { pending = nil }
                )
            }
        }
    }

    private func section<Content: View>(title: String, subtitle: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title3.weight(.semibold))
            Text(subtitle).font(.callout).foregroundStyle(.secondary)
            content()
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
            async let l = model.brew.leaves()
            async let a = model.brew.autoremoveDryRun()
            async let c = model.brew.cleanupDryRun()
            leaves = try await l
            autoremoveCandidates = try await a
            cleanupPreview = try await c
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func runAutoremove() async {
        errorMessage = nil
        do {
            try await model.brew.autoremove()
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func runCleanup(pruneAll: Bool) async {
        errorMessage = nil
        do {
            try await model.brew.cleanup(pruneAll: pruneAll)
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct FlowList: View {
    let items: [String]

    var body: some View {
        Text(items.joined(separator: ", "))
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 8))
    }
}
