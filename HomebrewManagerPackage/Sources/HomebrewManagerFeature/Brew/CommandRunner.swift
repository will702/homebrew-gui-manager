import Foundation

public enum CommandEvent: Sendable {
    case started(command: String)
    case stdout(String)
    case stderr(String)
    case finished(exitCode: Int32, duration: TimeInterval)
}

public struct CommandResult: Sendable {
    public let exitCode: Int32
    public let stdout: String
    public let stderr: String
    public let duration: TimeInterval

    public var succeeded: Bool { exitCode == 0 }
}

public protocol CommandRunning: Sendable {
    func run(executable: URL, arguments: [String], environment: [String: String]?) async throws -> CommandResult
    func stream(executable: URL, arguments: [String], environment: [String: String]?, exclusive: Bool) -> AsyncThrowingStream<CommandEvent, Error>
    func cancel()
}

public final class CommandRunner: CommandRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var runningProcesses: [ObjectIdentifier: Process] = [:]
    private var exclusiveProcess: Process?

    public init() {}

    public func cancel() {
        lock.lock()
        let processes = Array(runningProcesses.values)
        lock.unlock()
        for process in processes where process.isRunning {
            process.terminate()
        }
    }

    public func run(
        executable: URL,
        arguments: [String],
        environment: [String: String]? = nil
    ) async throws -> CommandResult {
        var stdoutChunks: [String] = []
        var stderrChunks: [String] = []
        var exitCode: Int32 = -1
        var duration: TimeInterval = 0

        for try await event in stream(
            executable: executable,
            arguments: arguments,
            environment: environment,
            exclusive: false
        ) {
            switch event {
            case .started:
                break
            case .stdout(let line):
                stdoutChunks.append(line)
            case .stderr(let line):
                stderrChunks.append(line)
            case .finished(let code, let d):
                exitCode = code
                duration = d
            }
        }

        return CommandResult(
            exitCode: exitCode,
            stdout: stdoutChunks.joined(),
            stderr: stderrChunks.joined(),
            duration: duration
        )
    }

    public func stream(
        executable: URL,
        arguments: [String],
        environment: [String: String]? = nil,
        exclusive: Bool = false
    ) -> AsyncThrowingStream<CommandEvent, Error> {
        AsyncThrowingStream { continuation in
            let process = Process()
            process.executableURL = executable
            process.arguments = arguments

            var env = ProcessInfo.processInfo.environment
            env["HOMEBREW_NO_AUTO_UPDATE"] = "1"
            env["HOMEBREW_NO_ENV_HINTS"] = "1"
            env["HOMEBREW_COLOR"] = "0"
            env["NO_COLOR"] = "1"
            // Keep brew quieter / faster for GUI use
            env["HOMEBREW_NO_ANALYTICS"] = "1"
            env["HOMEBREW_NO_INSTALL_CLEANUP"] = "1"
            if let environment {
                for (key, value) in environment {
                    env[key] = value
                }
            }
            process.environment = env

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe
            process.standardInput = FileHandle.nullDevice

            let command = ([executable.path] + arguments).joined(separator: " ")
            let start = Date()
            let processID = ObjectIdentifier(process)

            self.lock.lock()
            if exclusive {
                if self.exclusiveProcess != nil {
                    self.lock.unlock()
                    continuation.finish(throwing: BrewError.alreadyRunning)
                    return
                }
                // Cancel in-flight quiet reads so a mutate isn't blocked / interleaved oddly.
                let quiet = self.runningProcesses.values.filter { $0 !== self.exclusiveProcess }
                self.lock.unlock()
                for process in quiet where process.isRunning {
                    process.terminate()
                }
                self.lock.lock()
                self.exclusiveProcess = process
            } else if self.exclusiveProcess != nil {
                self.lock.unlock()
                continuation.finish(throwing: BrewError.alreadyRunning)
                return
            }
            self.runningProcesses[processID] = process
            self.lock.unlock()

            continuation.yield(.started(command: command))

            let stdoutHandle = stdoutPipe.fileHandleForReading
            let stderrHandle = stderrPipe.fileHandleForReading

            stdoutHandle.readabilityHandler = { handle in
                let data = handle.availableData
                guard !data.isEmpty else { return }
                if let text = String(data: data, encoding: .utf8) {
                    continuation.yield(.stdout(text))
                }
            }

            stderrHandle.readabilityHandler = { handle in
                let data = handle.availableData
                guard !data.isEmpty else { return }
                if let text = String(data: data, encoding: .utf8) {
                    continuation.yield(.stderr(text))
                }
            }

            process.terminationHandler = { proc in
                stdoutHandle.readabilityHandler = nil
                stderrHandle.readabilityHandler = nil

                let outData = stdoutHandle.readDataToEndOfFile()
                if !outData.isEmpty, let text = String(data: outData, encoding: .utf8) {
                    continuation.yield(.stdout(text))
                }
                let errData = stderrHandle.readDataToEndOfFile()
                if !errData.isEmpty, let text = String(data: errData, encoding: .utf8) {
                    continuation.yield(.stderr(text))
                }

                let duration = Date().timeIntervalSince(start)
                continuation.yield(.finished(exitCode: proc.terminationStatus, duration: duration))

                self.lock.lock()
                self.runningProcesses[processID] = nil
                if self.exclusiveProcess === process {
                    self.exclusiveProcess = nil
                }
                self.lock.unlock()

                continuation.finish()
            }

            continuation.onTermination = { @Sendable [weak self] _ in
                guard let self else { return }
                self.lock.lock()
                let current = self.runningProcesses[processID]
                self.lock.unlock()
                if current === process, process.isRunning {
                    process.terminate()
                }
            }

            do {
                try process.run()
            } catch {
                stdoutHandle.readabilityHandler = nil
                stderrHandle.readabilityHandler = nil
                self.lock.lock()
                self.runningProcesses[processID] = nil
                if self.exclusiveProcess === process {
                    self.exclusiveProcess = nil
                }
                self.lock.unlock()
                continuation.finish(throwing: error)
            }
        }
    }
}
