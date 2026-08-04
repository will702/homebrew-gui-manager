import SwiftUI

struct OutdatedView: View {
    @Bindable var model: AppModel

    @State private var items: [OutdatedPackage] = []
    @State private var selection = Set<OutdatedPackage.ID>()
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var pendingUpgrade: UpgradePlan?

    struct UpgradePlan: Identifiable {
        let id = UUID()
        let names: [String]
        var title: String { names.isEmpty ? "Upgrade all outdated packages?" : "Upgrade selected packages?" }
        var commandArgs: [String] { ["upgrade"] + names }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("\(items.count) outdated")
                    .foregroundStyle(.secondary)
                Spacer()
                if isLoading { LoadingOverlay() }
                Button("Select All") {
                    selection = Set(items.map(\.id))
                }
                .disabled(items.isEmpty)
                Button("Upgrade Selected…") {
                    let names = items.filter { selection.contains($0.id) }.map(\.name)
                    pendingUpgrade = UpgradePlan(names: names)
                }
                .disabled(selection.isEmpty || model.logStore.isBusy)
                Button("Upgrade All…") {
                    pendingUpgrade = UpgradePlan(names: [])
                }
                .disabled(items.isEmpty || model.logStore.isBusy)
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

            if !isLoading && items.isEmpty {
                EmptyStateView(
                    systemImage: "checkmark.seal",
                    title: "Everything is up to date",
                    message: "No outdated formulae or casks."
                )
            } else {
                Table(items, selection: $selection) {
                    TableColumn("Name") { (item: OutdatedPackage) in
                        HStack {
                            Text(item.name).fontWeight(.medium)
                            if item.pinned {
                                StatusBadge(title: "Pinned", tint: .orange)
                            }
                        }
                    }
                    TableColumn("Installed") { (item: OutdatedPackage) in
                        Text(item.installedSummary).foregroundStyle(.secondary)
                    }
                    TableColumn("Latest") { (item: OutdatedPackage) in
                        Text(item.currentVersion)
                    }
                    TableColumn("Type") { (item: OutdatedPackage) in
                        Text(item.kind.label).foregroundStyle(.secondary)
                    }
                    .width(80)
                }
            }
        }
        .navigationTitle("Outdated")
        .task { await reload() }
        .sheet(item: $pendingUpgrade) { plan in
            ConfirmCommandSheet(
                title: plan.title,
                message: plan.names.isEmpty
                    ? "Runs brew upgrade for all outdated packages."
                    : "Upgrades: \(plan.names.joined(separator: ", "))",
                command: brewCommand(plan.commandArgs),
                confirmLabel: "Upgrade",
                isDestructive: false,
                onConfirm: {
                    pendingUpgrade = nil
                    Task { await runUpgrade(names: plan.names) }
                },
                onCancel: { pendingUpgrade = nil }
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
            items = try await model.brew.outdated()
            selection = selection.intersection(Set(items.map(\.id)))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func runUpgrade(names: [String]) async {
        errorMessage = nil
        do {
            try await model.brew.upgrade(names: names)
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
