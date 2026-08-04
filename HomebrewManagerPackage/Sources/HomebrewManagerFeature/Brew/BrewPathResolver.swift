import Foundation

public enum BrewPathResolver: Sendable {
    public static let defaultCandidates = [
        "/opt/homebrew/bin/brew",
        "/usr/local/bin/brew"
    ]

    public static let customPathKey = "brewCustomPath"

    public static func resolve(customPath: String? = nil) -> URL? {
        let trimmed = customPath?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmed, !trimmed.isEmpty {
            let url = URL(fileURLWithPath: trimmed)
            if FileManager.default.isExecutableFile(atPath: url.path) {
                return url
            }
            return nil
        }

        for path in defaultCandidates {
            if FileManager.default.isExecutableFile(atPath: path) {
                return URL(fileURLWithPath: path)
            }
        }

        // Fall back to PATH lookup
        if let pathBrew = which("brew") {
            return URL(fileURLWithPath: pathBrew)
        }

        return nil
    }

    private static func which(_ name: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/which")
        process.arguments = [name]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let path = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let path, !path.isEmpty else { return nil }
            return path
        } catch {
            return nil
        }
    }
}
