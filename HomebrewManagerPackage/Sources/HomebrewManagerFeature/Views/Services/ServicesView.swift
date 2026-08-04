import SwiftUI

struct ServicesView: View {
    @Bindable var model: AppModel

    @State private var services: [ManagedService] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var pending: PendingServiceAction?

    struct PendingServiceAction: Identifiable {
        let id = UUID()
        let action: String
        let service: ManagedService

        var title: String { "\(action.capitalized) \(service.name)?" }
        var args: [String] { ["services", action, service.name] }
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

            if !isLoading && services.isEmpty {
                EmptyStateView(
                    systemImage: "gearshape.2",
                    title: "No services",
                    message: "No brew services are registered."
                )
            } else {
                Table(services) {
                    TableColumn("Name") { (s: ManagedService) in
                        Text(s.name).fontWeight(.medium)
                    }
                    TableColumn("Status") { (s: ManagedService) in
                        HStack {
                            Circle()
                                .fill(s.isRunning ? Color.green : Color.secondary.opacity(0.4))
                                .frame(width: 8, height: 8)
                            Text(s.status)
                        }
                    }
                    .width(120)
                    TableColumn("User") { (s: ManagedService) in
                        Text(s.user.isEmpty ? "—" : s.user).foregroundStyle(.secondary)
                    }
                    .width(100)
                    TableColumn("File") { (s: ManagedService) in
                        Text(s.file.isEmpty ? "—" : s.file)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    TableColumn("Actions") { (s: ManagedService) in
                        HStack(spacing: 6) {
                            Button("Start") { pending = .init(action: "start", service: s) }
                            Button("Stop") { pending = .init(action: "stop", service: s) }
                            Button("Restart") { pending = .init(action: "restart", service: s) }
                            Button("Run") { pending = .init(action: "run", service: s) }
                        }
                        .controlSize(.small)
                        .disabled(model.logStore.isBusy)
                    }
                    .width(min: 220, ideal: 260)
                }
            }
        }
        .navigationTitle("Services")
        .task { await reload() }
        .sheet(item: $pending) { item in
            ConfirmCommandSheet(
                title: item.title,
                message: "Runs brew services \(item.action) for this formula.",
                command: brewCommand(item.args),
                confirmLabel: item.action.capitalized,
                isDestructive: item.action == "stop",
                onConfirm: {
                    pending = nil
                    Task { await run(action: item.action, name: item.service.name) }
                },
                onCancel: { pending = nil }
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
            services = try await model.brew.listServices()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func run(action: String, name: String) async {
        errorMessage = nil
        do {
            try await model.brew.service(action: action, name: name)
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
