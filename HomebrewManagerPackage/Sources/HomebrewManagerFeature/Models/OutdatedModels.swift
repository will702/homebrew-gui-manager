import Foundation

public struct BrewOutdatedResponse: Codable, Sendable {
    public var formulae: [BrewOutdatedFormula]
    public var casks: [BrewOutdatedCask]
}

public struct BrewOutdatedFormula: Codable, Sendable, Identifiable, Hashable {
    public var name: String
    public var installedVersions: [String]
    public var currentVersion: String
    public var pinned: Bool?
    public var pinnedVersion: String?

    public var id: String { name }

    enum CodingKeys: String, CodingKey {
        case name, pinned
        case installedVersions = "installed_versions"
        case currentVersion = "current_version"
        case pinnedVersion = "pinned_version"
    }
}

public struct BrewOutdatedCask: Codable, Sendable, Identifiable, Hashable {
    public var name: String
    public var installedVersions: [String]
    public var currentVersion: String
    public var pinned: Bool?
    public var pinnedVersion: String?

    public var id: String { name }

    enum CodingKeys: String, CodingKey {
        case name, pinned
        case installedVersions = "installed_versions"
        case currentVersion = "current_version"
        case pinnedVersion = "pinned_version"
    }
}

public struct OutdatedPackage: Identifiable, Hashable, Sendable {
    public var id: String { name }
    public var name: String
    public var kind: PackageKind
    public var installedVersions: [String]
    public var currentVersion: String
    public var pinned: Bool

    public var installedSummary: String {
        installedVersions.joined(separator: ", ")
    }

    public init(formula: BrewOutdatedFormula) {
        name = formula.name
        kind = .formula
        installedVersions = formula.installedVersions
        currentVersion = formula.currentVersion
        pinned = formula.pinned ?? false
    }

    public init(cask: BrewOutdatedCask) {
        name = cask.name
        kind = .cask
        installedVersions = cask.installedVersions
        currentVersion = cask.currentVersion
        pinned = cask.pinned ?? false
    }
}
