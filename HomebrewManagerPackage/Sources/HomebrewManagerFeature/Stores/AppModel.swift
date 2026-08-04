import Foundation
import Observation
import SwiftUI

@Observable
@MainActor
public final class AppSettings {
    public var customBrewPath: String {
        didSet { UserDefaults.standard.set(customBrewPath, forKey: BrewPathResolver.customPathKey) }
    }

    public init() {
        self.customBrewPath = UserDefaults.standard.string(forKey: BrewPathResolver.customPathKey) ?? ""
    }

    public var resolvedBrewPath: String? {
        BrewPathResolver.resolve(customPath: customBrewPath)?.path
    }
}

public enum SidebarItem: String, CaseIterable, Identifiable, Hashable {
    case installed
    case outdated
    case search
    case maintenance
    case taps
    case services
    case doctor
    case settings

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .installed: "Installed"
        case .outdated: "Outdated"
        case .search: "Search"
        case .maintenance: "Leaves & Cleanup"
        case .taps: "Taps"
        case .services: "Services"
        case .doctor: "Doctor"
        case .settings: "Settings"
        }
    }

    public var systemImage: String {
        switch self {
        case .installed: "shippingbox"
        case .outdated: "arrow.triangle.2.circlepath"
        case .search: "magnifyingglass"
        case .maintenance: "trash"
        case .taps: "point.3.connected.trianglepath.dotted"
        case .services: "gearshape.2"
        case .doctor: "stethoscope"
        case .settings: "gearshape"
        }
    }
}

@Observable
@MainActor
public final class AppModel {
    public let settings: AppSettings
    public let logStore: CommandLogStore
    public let brew: BrewService

    public var selectedSidebar: SidebarItem = .installed
    public var globalError: String?
    public var brewMissingBannerDismissed = false

    public init() {
        let settings = AppSettings()
        let logStore = CommandLogStore()
        self.settings = settings
        self.logStore = logStore
        self.brew = BrewService(logStore: logStore, settings: settings)
    }

    public var showBrewMissing: Bool {
        !brew.isBrewAvailable && !brewMissingBannerDismissed
    }
}
