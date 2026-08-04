import SwiftUI

struct AppShellView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            if model.showBrewMissing {
                BrewMissingBanner(
                    onOpenSettings: { model.selectedSidebar = .settings },
                    onDismiss: { model.brewMissingBannerDismissed = true }
                )
            }

            NavigationSplitView {
                List(SidebarItem.allCases, selection: $model.selectedSidebar) { item in
                    Label(item.title, systemImage: item.systemImage)
                        .tag(item)
                }
                .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 260)
                .listStyle(.sidebar)
            } detail: {
                detailView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            ConsolePanel(logStore: model.logStore, onCancel: { model.brew.cancel() })
        }
        .frame(minWidth: 960, minHeight: 640)
    }

    @ViewBuilder
    private var detailView: some View {
        switch model.selectedSidebar {
        case .installed:
            InstalledView(model: model)
        case .outdated:
            OutdatedView(model: model)
        case .search:
            SearchView(model: model)
        case .maintenance:
            MaintenanceView(model: model)
        case .taps:
            TapsView(model: model)
        case .services:
            ServicesView(model: model)
        case .doctor:
            DoctorView(model: model)
        case .settings:
            SettingsView(model: model)
        }
    }
}
