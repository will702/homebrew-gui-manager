import SwiftUI

struct InstalledView: View {
    @Bindable var model: AppModel

    @State private var packages: [InstalledPackage] = []
    @State private var detailPackage: InstalledPackage?
    @State private var isLoadingDetail = false
    @State private var filter: PackageFilter = .all
    @State private var query = ""
    @State private var selection: InstalledPackage.ID?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var pendingAction: PendingAction?
    @State private var showDepsFor: InstalledPackage?
    @State private var dependents: [String] = []
    @State private var depsTreeText = ""
    @State private var isLoadingInsight = false
    @State private var detailTask: Task<Void, Never>?
    @State private var outdatedTask: Task<Void, Never>?

    enum PackageFilter: String, CaseIterable, Identifiable {
        case all, formulae, casks, pinned
        var id: String { rawValue }
        var title: String {
            switch self {
            case .all: "All"
            case .formulae: "Formulae"
            case .casks: "Casks"
            case .pinned: "Pinned"
            }
        }
    }

    enum PendingAction: Identifiable {
        case uninstall(InstalledPackage)
        case pin(InstalledPackage)
        case unpin(InstalledPackage)

        var id: String {
            switch self {
            case .uninstall(let p): "uninstall-\(p.id)"
            case .pin(let p): "pin-\(p.id)"
            case .unpin(let p): "unpin-\(p.id)"
            }
        }
    }

    private var filtered: [InstalledPackage] {
        packages.filter { pkg in
            switch filter {
            case .all: true
            case .formulae: pkg.kind == .formula
            case .casks: pkg.kind == .cask
            case .pinned: pkg.pinned
            }
        }
        .filter { pkg in
            query.isEmpty
                || pkg.name.localizedCaseInsensitiveContains(query)
                || (pkg.description?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    private var selectedPackage: InstalledPackage? {
        if let detailPackage, detailPackage.id == selection {
            return detailPackage
        }
        return filtered.first { $0.id == selection } ?? packages.first { $0.id == selection }
    }

    var body: some View {
        HSplitView {
            VStack(spacing: 0) {
                toolbar
                Divider()
                if let errorMessage {
                    ErrorBanner(message: errorMessage) { self.errorMessage = nil }
                        .padding(8)
                }
                packageTable
            }
            .frame(minWidth: 420)

            detailPane
                .frame(minWidth: 280)
        }
        .navigationTitle("Installed")
        .task { await reload() }
        .onChange(of: selection) { _, newValue in
            detailTask?.cancel()
            detailTask = Task { await loadDetail(for: newValue) }
        }
        .sheet(item: $pendingAction) { action in
            confirmSheet(for: action)
        }
        .sheet(item: $showDepsFor) { pkg in
            DependencyInsightSheet(
                package: pkg,
                treeText: depsTreeText,
                dependents: dependents,
                isLoading: isLoadingInsight
            ) {
                showDepsFor = nil
            }
            .task {
                await loadInsight(for: pkg)
            }
        }
    }

    private var toolbar: some View {
        HStack {
            Picker("Filter", selection: $filter) {
                ForEach(PackageFilter.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 360)

            TextField("Filter packages", text: $query)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 220)

            Spacer()

            if isLoading {
                LoadingOverlay()
            }

            Button {
                Task { await reload() }
            } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
            .disabled(isLoading || model.logStore.isBusy)
        }
        .padding(10)
    }

    private var packageTable: some View {
        Group {
            if !isLoading && filtered.isEmpty {
                EmptyStateView(
                    systemImage: "shippingbox",
                    title: "No packages",
                    message: query.isEmpty ? "No installed packages match this filter." : "No results for “\(query)”."
                )
            } else {
                Table(filtered, selection: $selection) {
                    TableColumn("Name") { (pkg: InstalledPackage) in
                        HStack(spacing: 6) {
                            Text(pkg.name)
                                .fontWeight(.medium)
                            if pkg.pinned {
                                StatusBadge(title: "Pinned", tint: .orange)
                            }
                            if pkg.outdated {
                                StatusBadge(title: "Outdated", tint: .blue)
                            }
                        }
                    }
                    .width(min: 140, ideal: 180)

                    TableColumn("Version") { (pkg: InstalledPackage) in
                        Text(pkg.version)
                            .foregroundStyle(.secondary)
                    }
                    .width(min: 80, ideal: 100)

                    TableColumn("Type") { (pkg: InstalledPackage) in
                        Text(pkg.kind.label)
                            .foregroundStyle(.secondary)
                    }
                    .width(70)

                    TableColumn("Tap") { (pkg: InstalledPackage) in
                        Text(pkg.tap ?? "—")
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .contextMenu(forSelectionType: InstalledPackage.ID.self) { ids in
                    if let id = ids.first, let pkg = packages.first(where: { $0.id == id }) {
                        Button("Show Dependencies / Why Installed") {
                            showDepsFor = pkg
                        }
                        Divider()
                        if pkg.kind == .formula {
                            if pkg.pinned {
                                Button("Unpin") { pendingAction = .unpin(pkg) }
                            } else {
                                Button("Pin") { pendingAction = .pin(pkg) }
                            }
                        }
                        Button("Uninstall…", role: .destructive) {
                            pendingAction = .uninstall(pkg)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var detailPane: some View {
        if let pkg = selectedPackage {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text(pkg.name)
                            .font(.title2.weight(.semibold))
                        if isLoadingDetail {
                            ProgressView()
                                .controlSize(.small)
                        }
                    }
                    if let description = pkg.description, !description.isEmpty {
                        Text(description)
                            .foregroundStyle(.secondary)
                    }

                    LabeledContent("Version", value: pkg.version)
                    LabeledContent("Type", value: pkg.kind.label)
                    if let tap = pkg.tap {
                        LabeledContent("Tap", value: tap)
                    }
                    LabeledContent("Pinned", value: pkg.pinned ? "Yes" : "No")
                    LabeledContent("Outdated", value: pkg.outdated ? "Yes" : "No")
                    if pkg.description != nil || pkg.homepage != nil {
                        LabeledContent("Installed on request", value: pkg.installedOnRequest ? "Yes" : "No")
                    }

                    if let homepage = pkg.homepage, let url = URL(string: homepage) {
                        Link(homepage, destination: url)
                            .lineLimit(2)
                    }

                    if !pkg.dependencies.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Dependencies")
                                .font(.headline)
                            Text(pkg.dependencies.joined(separator: ", "))
                                .textSelection(.enabled)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let caveats = pkg.caveats, !caveats.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Caveats")
                                .font(.headline)
                            Text(caveats)
                                .font(.system(.callout, design: .monospaced))
                                .textSelection(.enabled)
                        }
                    }

                    HStack {
                        Button("Dependencies / Why") {
                            showDepsFor = pkg
                        }
                        if pkg.kind == .formula {
                            if pkg.pinned {
                                Button("Unpin") { pendingAction = .unpin(pkg) }
                            } else {
                                Button("Pin") { pendingAction = .pin(pkg) }
                            }
                        }
                        Button("Uninstall…", role: .destructive) {
                            pendingAction = .uninstall(pkg)
                        }
                        .disabled(model.logStore.isBusy)
                    }
                    .padding(.top, 8)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(.background)
        } else {
            EmptyStateView(systemImage: "sidebar.right", title: "Select a package")
        }
    }

    @ViewBuilder
    private func confirmSheet(for action: PendingAction) -> some View {
        switch action {
        case .uninstall(let pkg):
            ConfirmCommandSheet(
                title: "Uninstall \(pkg.name)?",
                message: "This removes the package from your system. Dependent packages may break.",
                command: brewCommand(["uninstall"] + (pkg.kind == .cask ? ["--cask"] : []) + [pkg.name]),
                confirmLabel: "Uninstall",
                isDestructive: true,
                onConfirm: {
                    pendingAction = nil
                    Task { await runUninstall(pkg) }
                },
                onCancel: { pendingAction = nil }
            )
        case .pin(let pkg):
            ConfirmCommandSheet(
                title: "Pin \(pkg.name)?",
                message: "Pinned formulae are not upgraded by `brew upgrade`.",
                command: brewCommand(["pin", pkg.name]),
                confirmLabel: "Pin",
                isDestructive: false,
                onConfirm: {
                    pendingAction = nil
                    Task { await runPin(pkg, pin: true) }
                },
                onCancel: { pendingAction = nil }
            )
        case .unpin(let pkg):
            ConfirmCommandSheet(
                title: "Unpin \(pkg.name)?",
                message: "The formula will be eligible for upgrades again.",
                command: brewCommand(["unpin", pkg.name]),
                confirmLabel: "Unpin",
                isDestructive: false,
                onConfirm: {
                    pendingAction = nil
                    Task { await runPin(pkg, pin: false) }
                },
                onCancel: { pendingAction = nil }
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
            packages = try await model.brew.listInstalled()
            if selection == nil {
                selection = filtered.first?.id
            }
            detailTask?.cancel()
            detailTask = Task { await loadDetail(for: selection) }
            outdatedTask?.cancel()
            outdatedTask = Task { await refreshOutdatedBadges() }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadDetail(for id: InstalledPackage.ID?) async {
        guard let id,
              let base = packages.first(where: { $0.id == id }) else {
            detailPackage = nil
            return
        }
        detailPackage = base
        isLoadingDetail = true
        defer { isLoadingDetail = false }
        do {
            if let rich = try await model.brew.packageInfo(name: base.name) {
                guard !Task.isCancelled, selection == id else { return }
                // Preserve list-level pin/outdated flags when info omits them oddly
                var merged = rich
                merged.pinned = base.pinned || rich.pinned
                merged.outdated = base.outdated || rich.outdated
                detailPackage = merged
            }
        } catch is CancellationError {
            // ignore
        } catch {
            // Keep lightweight row data if detail fetch fails
        }
    }

    private func refreshOutdatedBadges() async {
        do {
            let outdated = try await model.brew.outdated()
            let names = Set(outdated.map(\.name))
            guard !Task.isCancelled else { return }
            packages = packages.map { pkg in
                var copy = pkg
                copy.outdated = names.contains(pkg.name)
                return copy
            }
            if let detailPackage, names.contains(detailPackage.name) {
                var copy = detailPackage
                copy.outdated = true
                self.detailPackage = copy
            }
        } catch {
            // Non-fatal — Outdated tab still works
        }
    }

    private func runUninstall(_ pkg: InstalledPackage) async {
        errorMessage = nil
        do {
            try await model.brew.uninstall(name: pkg.name, kind: pkg.kind)
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func runPin(_ pkg: InstalledPackage, pin: Bool) async {
        errorMessage = nil
        do {
            if pin {
                try await model.brew.pin(name: pkg.name)
            } else {
                try await model.brew.unpin(name: pkg.name)
            }
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadInsight(for pkg: InstalledPackage) async {
        isLoadingInsight = true
        depsTreeText = ""
        dependents = []
        defer { isLoadingInsight = false }
        do {
            async let tree = model.brew.dependencyTree(name: pkg.name)
            async let uses = model.brew.usesInstalled(name: pkg.name)
            depsTreeText = try await tree
            dependents = try await uses
        } catch {
            depsTreeText = error.localizedDescription
        }
    }
}

struct DependencyInsightSheet: View {
    let package: InstalledPackage
    let treeText: String
    let dependents: [String]
    let isLoading: Bool
    let onClose: () -> Void

    private var tree: [DependencyNode] {
        DependencyNode.parseTree(treeText)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(package.name)
                    .font(.title2.weight(.semibold))
                Spacer()
                Button("Done", action: onClose)
                    .keyboardShortcut(.defaultAction)
            }
            .padding()

            Divider()

            if isLoading {
                ProgressView("Loading dependency info…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HSplitView {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Dependency tree")
                            .font(.headline)
                        if tree.isEmpty {
                            ScrollView {
                                Text(treeText.isEmpty ? "No dependency tree." : treeText)
                                    .font(.system(.caption, design: .monospaced))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        } else {
                            List(tree, children: \.outlineChildren) { node in
                                Text(node.name)
                                    .font(.system(.body, design: .monospaced))
                            }
                        }
                    }
                    .padding()
                    .frame(minWidth: 280)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Why installed (dependents)")
                            .font(.headline)
                        Text("`brew uses --installed \(package.name)`")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if dependents.isEmpty {
                            Text("No installed packages depend on this one (or it is a leaf / top-level install).")
                                .foregroundStyle(.secondary)
                        } else {
                            List(dependents, id: \.self) { name in
                                Text(name)
                            }
                        }
                        Spacer()
                    }
                    .padding()
                    .frame(minWidth: 240)
                }
            }
        }
        .frame(minWidth: 640, minHeight: 420)
    }
}
