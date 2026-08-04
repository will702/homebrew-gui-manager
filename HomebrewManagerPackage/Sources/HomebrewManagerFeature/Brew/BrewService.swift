import Foundation

/// Brew facade. Heavy I/O and JSON decode run off the main actor; log updates hop to MainActor.
public final class BrewService: @unchecked Sendable {
    private let runner: CommandRunning
    private let logStore: CommandLogStore
    private let settings: AppSettings

    public init(
        runner: CommandRunning = CommandRunner(),
        logStore: CommandLogStore,
        settings: AppSettings
    ) {
        self.runner = runner
        self.logStore = logStore
        self.settings = settings
    }

    @MainActor
    public var brewURL: URL? {
        BrewPathResolver.resolve(customPath: settings.customBrewPath)
    }

    @MainActor
    public var isBrewAvailable: Bool {
        brewURL != nil
    }

    public func cancel() {
        runner.cancel()
    }

    // MARK: - Read APIs (quiet — no bulk output in console)

    /// Fast installed list via `brew list --versions` (avoids multi-hundred-KB `info --json`).
    public func listInstalled() async throws -> [InstalledPackage] {
        async let formulaeText = brewText(["list", "--formula", "--versions"], quiet: true)
        async let casksText = brewText(["list", "--cask", "--versions"], quiet: true)
        async let pinnedText = brewText(["list", "--pinned"], quiet: true, allowFailure: true)

        let (f, c, pinnedRaw) = try await (formulaeText, casksText, pinnedText)
        let pinned = Set(parseNameLines(pinnedRaw))

        let formulae = parseVersionList(f).map { name, version in
            InstalledPackage(
                id: name,
                name: name,
                kind: .formula,
                version: version,
                pinned: pinned.contains(name),
                outdated: false
            )
        }
        let casks = parseVersionList(c).map { name, version in
            InstalledPackage(
                id: name,
                name: name,
                kind: .cask,
                version: version,
                pinned: false,
                outdated: false
            )
        }

        return (formulae + casks).sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    public func packageInfo(name: String) async throws -> InstalledPackage? {
        let data = try await brewData(["info", "--json=v2", name], quiet: true)
        let decoded = try decode(BrewInfoResponse.self, from: data)
        if let formula = decoded.formulae.first {
            return InstalledPackage(formula: formula)
        }
        if let cask = decoded.casks.first {
            return InstalledPackage(cask: cask)
        }
        return nil
    }

    public func outdated() async throws -> [OutdatedPackage] {
        let data = try await brewData(["outdated", "--json=v2"], quiet: true)
        let decoded = try decode(BrewOutdatedResponse.self, from: data)
        let formulae = decoded.formulae.map(OutdatedPackage.init(formula:))
        let casks = decoded.casks.map(OutdatedPackage.init(cask:))
        return (formulae + casks).sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    public func search(query: String) async throws -> [SearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        async let formulaeOut = brewText(["search", "--formulae", trimmed], quiet: true, allowFailure: true)
        async let casksOut = brewText(["search", "--casks", trimmed], quiet: true, allowFailure: true)

        let (fText, cText) = try await (formulaeOut, casksOut)
        let formulae = parseNameLines(fText).map { SearchResult(name: $0, kind: .formula) }
        let casks = parseNameLines(cText).map { SearchResult(name: $0, kind: .cask) }
        return formulae + casks
    }

    public func leaves() async throws -> [String] {
        let text = try await brewText(["leaves"], quiet: true)
        return parseNameLines(text)
    }

    public func autoremoveDryRun() async throws -> [String] {
        let text = try await brewText(["autoremove", "--dry-run"], quiet: true, allowFailure: true)
        return parseAutoremoveCandidates(text)
    }

    public func cleanupDryRun() async throws -> String {
        try await brewText(["cleanup", "-n"], quiet: true, allowFailure: true)
    }

    public func listTaps() async throws -> [BrewTap] {
        let text = try await brewText(["tap"], quiet: true)
        return parseNameLines(text).map(BrewTap.init(name:))
    }

    public func listServices() async throws -> [ManagedService] {
        let text = try await brewText(["services", "list"], quiet: true, allowFailure: true)
        return ManagedService.parseList(text)
    }

    public func doctor() async throws -> String {
        // Doctor output is useful in the console — stream it.
        try await brewText(["doctor"], quiet: false, allowFailure: true)
    }

    public func version() async throws -> String {
        try await brewText(["--version"], quiet: true)
    }

    public func config() async throws -> String {
        try await brewText(["config"], quiet: true, allowFailure: true)
    }

    public func dependencyTree(name: String) async throws -> String {
        try await brewText(["deps", "--tree", name], quiet: true, allowFailure: true)
    }

    public func usesInstalled(name: String) async throws -> [String] {
        let text = try await brewText(["uses", "--installed", name], quiet: true, allowFailure: true)
        return parseNameLines(text)
    }

    // MARK: - Mutating APIs (streamed + exclusive)

    @discardableResult
    public func install(name: String, kind: PackageKind) async throws -> CommandResult {
        var args = ["install"]
        if kind == .cask { args.append("--cask") }
        args.append(name)
        return try await brewStreamed(args)
    }

    @discardableResult
    public func uninstall(name: String, kind: PackageKind) async throws -> CommandResult {
        var args = ["uninstall"]
        if kind == .cask { args.append("--cask") }
        args.append(name)
        return try await brewStreamed(args)
    }

    @discardableResult
    public func upgrade(names: [String] = []) async throws -> CommandResult {
        try await brewStreamed(["upgrade"] + names)
    }

    @discardableResult
    public func pin(name: String) async throws -> CommandResult {
        try await brewStreamed(["pin", name])
    }

    @discardableResult
    public func unpin(name: String) async throws -> CommandResult {
        try await brewStreamed(["unpin", name])
    }

    @discardableResult
    public func cleanup(pruneAll: Bool = false) async throws -> CommandResult {
        var args = ["cleanup"]
        if pruneAll { args.append("--prune=all") }
        return try await brewStreamed(args)
    }

    @discardableResult
    public func autoremove() async throws -> CommandResult {
        try await brewStreamed(["autoremove"])
    }

    @discardableResult
    public func tap(_ name: String) async throws -> CommandResult {
        try await brewStreamed(["tap", name])
    }

    @discardableResult
    public func untap(_ name: String) async throws -> CommandResult {
        try await brewStreamed(["untap", name])
    }

    @discardableResult
    public func service(action: String, name: String) async throws -> CommandResult {
        try await brewStreamed(["services", action, name])
    }

    // MARK: - Internals

    private func requireBrewURL() async throws -> URL {
        let url = await MainActor.run { brewURL }
        guard let url else { throw BrewError.brewNotFound }
        return url
    }

    private func brewData(
        _ arguments: [String],
        quiet: Bool,
        allowFailure: Bool = false
    ) async throws -> Data {
        let text = try await brewText(arguments, quiet: quiet, allowFailure: allowFailure)
        if let jsonStart = text.firstIndex(of: "{") ?? text.firstIndex(of: "[") {
            return Data(text[jsonStart...].utf8)
        }
        return Data(text.utf8)
    }

    private func brewText(
        _ arguments: [String],
        quiet: Bool,
        allowFailure: Bool = false
    ) async throws -> String {
        let url = try await requireBrewURL()
        let result = try await runLogged(
            executable: url,
            arguments: arguments,
            quiet: quiet,
            exclusive: false
        )
        if !result.succeeded && !allowFailure {
            throw BrewError.nonZeroExit(
                command: ([url.path] + arguments).joined(separator: " "),
                code: result.exitCode,
                stderr: result.stderr
            )
        }
        return result.stdout.isEmpty ? result.stderr : result.stdout
    }

    private func brewStreamed(_ arguments: [String]) async throws -> CommandResult {
        let url = try await requireBrewURL()
        let result = try await runLogged(
            executable: url,
            arguments: arguments,
            quiet: false,
            exclusive: true
        )
        if !result.succeeded {
            throw BrewError.nonZeroExit(
                command: ([url.path] + arguments).joined(separator: " "),
                code: result.exitCode,
                stderr: result.stderr
            )
        }
        return result
    }

    private func runLogged(
        executable: URL,
        arguments: [String],
        quiet: Bool,
        exclusive: Bool
    ) async throws -> CommandResult {
        let command = ([executable.path] + arguments).joined(separator: " ")
        let entryID = await MainActor.run {
            logStore.begin(command: command, suppressOutput: quiet)
        }

        var stdout = ""
        var stderr = ""
        var exitCode: Int32 = -1
        var duration: TimeInterval = 0

        do {
            for try await event in runner.stream(
                executable: executable,
                arguments: arguments,
                environment: nil,
                exclusive: exclusive
            ) {
                switch event {
                case .started:
                    break
                case .stdout(let chunk):
                    stdout += chunk
                    if !quiet {
                        await MainActor.run {
                            logStore.appendOutput(entryID: entryID, text: chunk, isError: false)
                        }
                    }
                case .stderr(let chunk):
                    stderr += chunk
                    if !quiet {
                        await MainActor.run {
                            logStore.appendOutput(entryID: entryID, text: chunk, isError: true)
                        }
                    }
                case .finished(let code, let d):
                    exitCode = code
                    duration = d
                }
            }
            await MainActor.run {
                logStore.finish(entryID: entryID, exitCode: exitCode, duration: duration)
            }
            return CommandResult(exitCode: exitCode, stdout: stdout, stderr: stderr, duration: duration)
        } catch {
            await MainActor.run {
                logStore.finish(
                    entryID: entryID,
                    exitCode: -1,
                    duration: duration,
                    errorMessage: error.localizedDescription
                )
            }
            throw error
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw BrewError.decodingFailed(error.localizedDescription)
        }
    }

    private func parseVersionList(_ text: String) -> [(String, String)] {
        parseNameLines(text).compactMap { line in
            let parts = line.split(whereSeparator: \.isWhitespace).map(String.init)
            guard let name = parts.first else { return nil }
            let version = parts.dropFirst().joined(separator: " ")
            return (name, version.isEmpty ? "—" : version)
        }
    }

    private func parseNameLines(_ text: String) -> [String] {
        text
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .filter { !$0.hasPrefix("==>") }
            .filter { !$0.lowercased().hasPrefix("warning:") }
            .filter { !$0.lowercased().hasPrefix("error:") }
            .filter { !$0.contains("No formulae") && !$0.contains("No casks") }
    }

    private func parseAutoremoveCandidates(_ text: String) -> [String] {
        var names: [String] = []
        for line in text.split(whereSeparator: \.isNewline).map(String.init) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.lowercased().hasPrefix("would remove") {
                let remainder = trimmed
                    .split(separator: ":", maxSplits: 1)
                    .last
                    .map(String.init)?
                    .trimmingCharacters(in: .whitespaces) ?? ""
                names.append(contentsOf: remainder.split(whereSeparator: \.isWhitespace).map(String.init))
            } else if !trimmed.isEmpty,
                      !trimmed.lowercased().hasPrefix("warning"),
                      !trimmed.hasPrefix("==>") {
                if !trimmed.contains(" ") {
                    names.append(trimmed)
                }
            }
        }
        return names.filter { !$0.isEmpty }
    }
}
