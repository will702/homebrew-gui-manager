import Foundation
import Observation

public struct CommandLogEntry: Identifiable, Sendable, Hashable {
    public let id: UUID
    public var command: String
    public var output: String
    public var startedAt: Date
    public var finishedAt: Date?
    public var exitCode: Int32?
    public var duration: TimeInterval?
    public var isRunning: Bool
    public var errorMessage: String?
    /// When true, body was omitted from the console (quiet/bulk JSON reads).
    public var outputSuppressed: Bool

    public init(command: String, outputSuppressed: Bool = false) {
        self.id = UUID()
        self.command = command
        self.output = ""
        self.startedAt = Date()
        self.isRunning = true
        self.outputSuppressed = outputSuppressed
    }

    /// Cap what SwiftUI tries to lay out for a single entry.
    public var displayOutput: String {
        let limit = 32_768
        if output.count <= limit { return output }
        return "…(truncated)\n" + String(output.suffix(limit))
    }
}

@Observable
@MainActor
public final class CommandLogStore {
    public private(set) var entries: [CommandLogEntry] = []
    public private(set) var isBusy: Bool = false
    public var isConsoleExpanded: Bool = true
    /// Bumps when console should scroll; avoids recomputing combinedOutput in views.
    public private(set) var scrollToken: UInt64 = 0

    private var pendingAppends: [UUID: (text: String, isError: Bool)] = [:]
    private var flushTask: Task<Void, Never>?

    public init() {}

    public var combinedOutput: String {
        entries.map { entry in
            var block = "$ \(entry.command)\n"
            if entry.outputSuppressed && entry.output.isEmpty {
                block += "(output hidden — bulk/read command)\n"
            } else {
                block += entry.output
            }
            if let code = entry.exitCode {
                let duration = entry.duration.map { String(format: "%.1fs", $0) } ?? ""
                block += "\n[exit \(code)\(duration.isEmpty ? "" : " · \(duration)")]\n"
            } else if let error = entry.errorMessage {
                block += "\n[error: \(error)]\n"
            }
            return block
        }.joined(separator: "\n")
    }

    @discardableResult
    public func begin(command: String, suppressOutput: Bool = false) -> UUID {
        let entry = CommandLogEntry(command: command, outputSuppressed: suppressOutput)
        entries.append(entry)
        isBusy = true
        scrollToken &+= 1
        return entry.id
    }

    public func appendOutput(entryID: UUID, text: String, isError: Bool) {
        guard let index = entries.firstIndex(where: { $0.id == entryID }) else { return }
        if entries[index].outputSuppressed { return }

        // Coalesce high-frequency pipe chunks onto the next runloop tick.
        if var existing = pendingAppends[entryID] {
            existing.text += text
            pendingAppends[entryID] = existing
        } else {
            pendingAppends[entryID] = (text, isError)
        }
        scheduleFlush()
    }

    public func finish(entryID: UUID, exitCode: Int32, duration: TimeInterval, errorMessage: String? = nil) {
        flushPendingImmediately()
        guard let index = entries.firstIndex(where: { $0.id == entryID }) else { return }
        entries[index].exitCode = exitCode
        entries[index].duration = duration
        entries[index].finishedAt = Date()
        entries[index].isRunning = false
        entries[index].errorMessage = errorMessage
        if entries[index].outputSuppressed, entries[index].output.isEmpty {
            entries[index].output = "(completed in \(String(format: "%.1f", duration))s — output not shown)\n"
        }
        isBusy = entries.contains(where: \.isRunning)
        scrollToken &+= 1
    }

    public func clear() {
        flushTask?.cancel()
        flushTask = nil
        pendingAppends.removeAll()
        entries.removeAll()
        scrollToken &+= 1
    }

    private func scheduleFlush() {
        guard flushTask == nil else { return }
        flushTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(80))
            self.flushPendingImmediately()
            self.flushTask = nil
        }
    }

    private func flushPendingImmediately() {
        guard !pendingAppends.isEmpty else { return }
        let batch = pendingAppends
        pendingAppends.removeAll()
        for (entryID, chunk) in batch {
            guard let index = entries.firstIndex(where: { $0.id == entryID }) else { continue }
            entries[index].output += chunk.text
            // Soft-cap stored console text so Observation doesn't thrash on multi-MB buffers.
            let maxStored = 200_000
            if entries[index].output.count > maxStored {
                entries[index].output = "…(truncated)\n" + String(entries[index].output.suffix(maxStored))
            }
        }
        scrollToken &+= 1
    }
}
