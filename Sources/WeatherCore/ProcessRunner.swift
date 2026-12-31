import Foundation

#if os(Linux)
    import Glibc
#else
    import Darwin
#endif

public enum ProcessRunnerError: Error, LocalizedError, Equatable, Sendable {
    case timedOut(TimeInterval)

    public var errorDescription: String? {
        switch self {
        case .timedOut(let timeout):
            "Command timed out after \(timeout.formatted()) seconds."
        }
    }
}

public struct CommandResult: Equatable, Sendable {
    public let status: Int32
    public let standardOutput: String
    public let standardError: String

    public init(status: Int32, standardOutput: String, standardError: String) {
        self.status = status
        self.standardOutput = standardOutput
        self.standardError = standardError
    }
}

public protocol CommandRunning: Sendable {
    func run(executable: URL, arguments: [String]) throws -> CommandResult
}

public struct ProcessRunner: CommandRunning {
    private let timeout: TimeInterval?

    public init(timeout: TimeInterval? = nil) {
        self.timeout = timeout
    }

    public func run(executable: URL, arguments: [String]) throws -> CommandResult {
        let process = Process()
        let output = Pipe()
        let error = Pipe()
        process.executableURL = executable
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = error

        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }

        try process.run()
        output.fileHandleForWriting.closeFile()
        error.fileHandleForWriting.closeFile()
        let captures = ProcessCaptures()
        let reads = DispatchGroup()
        reads.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            captures.setOutput(output.fileHandleForReading.readDataToEndOfFile())
            reads.leave()
        }
        reads.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            captures.setError(error.fileHandleForReading.readDataToEndOfFile())
            reads.leave()
        }

        let timedOut =
            timeout.map {
                exited.wait(timeout: .now() + $0) == .timedOut
            }
            ?? {
                exited.wait()
                return false
            }()
        if timedOut {
            if process.isRunning {
                process.terminate()
            }
            if exited.wait(timeout: .now() + 1) == .timedOut {
                if process.isRunning {
                    kill(process.processIdentifier, SIGKILL)
                }
                exited.wait()
            }
        }
        reads.wait()

        if timedOut {
            throw ProcessRunnerError.timedOut(timeout ?? 0)
        }

        return CommandResult(
            status: process.terminationStatus,
            standardOutput: String(decoding: captures.output, as: UTF8.self),
            standardError: String(decoding: captures.error, as: UTF8.self)
        )
    }
}

private final class ProcessCaptures: @unchecked Sendable {
    private let lock = NSLock()
    private var outputData = Data()
    private var errorData = Data()

    var output: Data { lock.withLock { outputData } }
    var error: Data { lock.withLock { errorData } }

    func setOutput(_ data: Data) { lock.withLock { outputData = data } }
    func setError(_ data: Data) { lock.withLock { errorData = data } }
}
