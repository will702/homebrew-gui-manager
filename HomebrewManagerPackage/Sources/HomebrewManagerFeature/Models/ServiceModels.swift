import Foundation

public struct ManagedService: Identifiable, Hashable, Sendable {
    public var id: String { name }
    public var name: String
    public var status: String
    public var user: String
    public var file: String

    public var isRunning: Bool {
        let normalized = status.lowercased()
        return normalized == "started" || normalized == "running" || normalized.hasPrefix("started")
    }

    public init(name: String, status: String, user: String, file: String) {
        self.name = name
        self.status = status
        self.user = user
        self.file = file
    }

    /// Parses a line from `brew services list` (space-separated columns).
    public static func parseList(_ output: String) -> [ManagedService] {
        let lines = output
            .split(whereSeparator: \.isNewline)
            .map(String.init)
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }

        guard lines.count > 1 else { return [] }

        return lines.dropFirst().compactMap { line in
            let parts = line.split(whereSeparator: \.isWhitespace).map(String.init)
            guard parts.count >= 2 else { return nil }
            let name = parts[0]
            let status = parts[1]
            let user = parts.count > 2 ? parts[2] : ""
            let file = parts.count > 3 ? parts[3...].joined(separator: " ") : ""
            return ManagedService(name: name, status: status, user: user, file: file)
        }
    }
}

public struct BrewTap: Identifiable, Hashable, Sendable {
    public var id: String { name }
    public var name: String

    public init(name: String) {
        self.name = name
    }
}

public struct SearchResult: Identifiable, Hashable, Sendable {
    public var id: String { "\(kind.rawValue):\(name)" }
    public var name: String
    public var kind: PackageKind

    public init(name: String, kind: PackageKind) {
        self.name = name
        self.kind = kind
    }
}

public struct DependencyNode: Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var children: [DependencyNode]

    public init(id: String = UUID().uuidString, name: String, children: [DependencyNode] = []) {
        self.id = id
        self.name = name
        self.children = children
    }

    /// OutlineGroup/List children key path expects an optional array.
    public var outlineChildren: [DependencyNode]? {
        children.isEmpty ? nil : children
    }

    /// Parses `brew deps --tree` output into a forest. Uses indentation / box-drawing depth.
    public static func parseTree(_ output: String) -> [DependencyNode] {
        class Builder {
            let depth: Int
            let name: String
            var children: [Builder] = []
            init(depth: Int, name: String) { self.depth = depth; self.name = name }
            func build() -> DependencyNode {
                DependencyNode(name: name, children: children.map { $0.build() })
            }
        }

        var roots: [Builder] = []
        var stack: [Builder] = []

        for rawLine in output.split(whereSeparator: \.isNewline) {
            let line = String(rawLine)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            if trimmed.hasPrefix("Warning:") || trimmed.hasPrefix("==>") { continue }

            let depth = line.prefix(while: {
                $0 == " " || $0 == "\t" || $0 == "│" || $0 == "├" || $0 == "└" || $0 == "─" || $0 == ":"
            }).count

            let name = trimmed
                .replacingOccurrences(of: #"^[│├└─:\s]+"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { continue }

            let node = Builder(depth: depth, name: name)
            while let last = stack.last, last.depth >= depth {
                stack.removeLast()
            }
            if let parent = stack.last {
                parent.children.append(node)
            } else {
                roots.append(node)
            }
            stack.append(node)
        }

        return roots.map { $0.build() }
    }
}
