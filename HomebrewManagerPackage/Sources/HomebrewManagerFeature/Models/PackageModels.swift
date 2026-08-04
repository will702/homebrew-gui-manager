import Foundation

// MARK: - Installed info JSON (brew info --json=v2 --installed)

public struct BrewInfoResponse: Codable, Sendable {
    public var formulae: [BrewFormula]
    public var casks: [BrewCask]
}

public struct BrewFormula: Codable, Sendable, Identifiable, Hashable {
    public var name: String
    public var fullName: String
    public var tap: String?
    public var desc: String?
    public var homepage: String?
    public var versions: BrewVersions?
    public var dependencies: [String]?
    public var buildDependencies: [String]?
    public var caveats: String?
    public var installed: [BrewInstalledKeg]?
    public var linkedKeg: String?
    public var pinned: Bool?
    public var outdated: Bool?
    public var deprecated: Bool?
    public var disabled: Bool?

    public var id: String { fullName }

    public var installedVersion: String? {
        installed?.last?.version ?? linkedKeg
    }

    public var installedOnRequest: Bool {
        installed?.last?.installedOnRequest ?? false
    }

    enum CodingKeys: String, CodingKey {
        case name
        case fullName = "full_name"
        case tap, desc, homepage, versions, dependencies, caveats, installed, pinned, outdated, deprecated, disabled
        case buildDependencies = "build_dependencies"
        case linkedKeg = "linked_keg"
    }
}

public struct BrewVersions: Codable, Sendable, Hashable {
    public var stable: String?
    public var head: String?
    public var bottle: Bool?
}

public struct BrewInstalledKeg: Codable, Sendable, Hashable {
    public var version: String
    public var usedOptions: [String]?
    public var builtAsBottle: Bool?
    public var pouredFromBottle: Bool?
    public var time: Int?
    public var installedOnRequest: Bool?

    enum CodingKeys: String, CodingKey {
        case version, time
        case usedOptions = "used_options"
        case builtAsBottle = "built_as_bottle"
        case pouredFromBottle = "poured_from_bottle"
        case installedOnRequest = "installed_on_request"
    }
}

public struct BrewCask: Codable, Sendable, Identifiable, Hashable {
    public var token: String
    public var fullToken: String?
    public var tap: String?
    public var name: [String]?
    public var desc: String?
    public var homepage: String?
    public var version: String?
    public var installed: String?
    public var pinned: Bool?
    public var outdated: Bool?
    public var caveats: String?
    public var deprecated: Bool?
    public var disabled: Bool?

    public var id: String { fullToken ?? token }

    public var displayName: String {
        name?.first ?? token
    }

    enum CodingKeys: String, CodingKey {
        case token, tap, name, desc, homepage, version, installed, pinned, outdated, caveats, deprecated, disabled
        case fullToken = "full_token"
    }
}

// MARK: - Unified installed package for UI

public enum PackageKind: String, Sendable, CaseIterable, Identifiable {
    case formula
    case cask

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .formula: "Formula"
        case .cask: "Cask"
        }
    }
}

public struct InstalledPackage: Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var kind: PackageKind
    public var version: String
    public var tap: String?
    public var description: String?
    public var homepage: String?
    public var pinned: Bool
    public var outdated: Bool
    public var installedOnRequest: Bool
    public var dependencies: [String]
    public var caveats: String?

    public init(
        id: String,
        name: String,
        kind: PackageKind,
        version: String,
        tap: String? = nil,
        description: String? = nil,
        homepage: String? = nil,
        pinned: Bool = false,
        outdated: Bool = false,
        installedOnRequest: Bool = false,
        dependencies: [String] = [],
        caveats: String? = nil
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.version = version
        self.tap = tap
        self.description = description
        self.homepage = homepage
        self.pinned = pinned
        self.outdated = outdated
        self.installedOnRequest = installedOnRequest
        self.dependencies = dependencies
        self.caveats = caveats
    }

    public init(formula: BrewFormula) {
        self.init(
            id: formula.fullName,
            name: formula.name,
            kind: .formula,
            version: formula.installedVersion ?? formula.versions?.stable ?? "—",
            tap: formula.tap,
            description: formula.desc,
            homepage: formula.homepage,
            pinned: formula.pinned ?? false,
            outdated: formula.outdated ?? false,
            installedOnRequest: formula.installedOnRequest,
            dependencies: formula.dependencies ?? [],
            caveats: formula.caveats
        )
    }

    public init(cask: BrewCask) {
        self.init(
            id: cask.fullToken ?? cask.token,
            name: cask.token,
            kind: .cask,
            version: cask.installed ?? cask.version ?? "—",
            tap: cask.tap,
            description: cask.desc ?? cask.displayName,
            homepage: cask.homepage,
            pinned: cask.pinned ?? false,
            outdated: cask.outdated ?? false,
            installedOnRequest: true,
            dependencies: [],
            caveats: cask.caveats
        )
    }
}
