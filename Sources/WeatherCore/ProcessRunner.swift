import Foundation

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
    public init() {}

    public func run(executable: URL, arguments: [String]) throws -> CommandResult {
        let process = Process()
        let output = Pipe()
        let error = Pipe()
        process.executableURL = executable
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = error

        try process.run()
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
        process.waitUntilExit()
        reads.wait()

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
