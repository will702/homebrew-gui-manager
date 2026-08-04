import Foundation

public enum BrewError: LocalizedError, Sendable {
    case brewNotFound
    case invalidPath(String)
    case nonZeroExit(command: String, code: Int32, stderr: String)
    case decodingFailed(String)
    case cancelled
    case alreadyRunning

    public var errorDescription: String? {
        switch self {
        case .brewNotFound:
            return "Homebrew was not found. Install it from https://brew.sh or set a custom path in Settings."
        case .invalidPath(let path):
            return "Brew executable not found at \(path)."
        case .nonZeroExit(let command, let code, let stderr):
            let detail = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            if detail.isEmpty {
                return "Command failed (\(code)): \(command)"
            }
            return "Command failed (\(code)): \(command)\n\(detail)"
        case .decodingFailed(let message):
            return "Failed to parse brew output: \(message)"
        case .cancelled:
            return "Command was cancelled."
        case .alreadyRunning:
            return "Another brew command is already running."
        }
    }
}
