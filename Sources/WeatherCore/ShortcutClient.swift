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
        process.waitUntilExit()

        return CommandResult(
            status: process.terminationStatus,
            standardOutput: String(
                decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self),
            standardError: String(
                decoding: error.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        )
    }
}

public struct ShortcutClient<Runner: CommandRunning> {
    public enum ClientError: Error, LocalizedError {
        case commandFailed(String)

        public var errorDescription: String? {
            switch self {
            case .commandFailed(let message): message
            }
        }
    }

    public static var defaultName: String { "apple-weather-cli" }

    private let runner: Runner
    private let shortcutsURL: URL

    public init(
        runner: Runner,
        shortcutsURL: URL = URL(fileURLWithPath: "/usr/bin/shortcuts")
    ) {
        self.runner = runner
        self.shortcutsURL = shortcutsURL
    }

    public func fetch(location: String?, shortcutName: String = Self.defaultName) throws -> String {
        var arguments = ["run", shortcutName]
        var inputURL: URL?

        if let location, !location.isEmpty {
            let directory = FileManager.default.temporaryDirectory.appending(
                path: "apple-weather-cli-\(UUID().uuidString)", directoryHint: .isDirectory
            )
            try FileManager.default.createDirectory(
                at: directory, withIntermediateDirectories: true)
            let url = directory.appending(path: "location.txt")
            try Data(location.utf8).write(to: url, options: .atomic)
            arguments += ["--input-path", url.path]
            inputURL = directory
        }

        defer {
            if let inputURL { try? FileManager.default.removeItem(at: inputURL) }
        }

        let result = try runner.run(executable: shortcutsURL, arguments: arguments)
        guard result.status == 0 else {
            let detail = result.standardError.trimmingCharacters(in: .whitespacesAndNewlines)
                .replacing(/^Error:\s*/, with: "")
            let message = detail.isEmpty ? "The Shortcuts command failed." : detail
            throw ClientError.commandFailed(
                "\(message) Run 'apple-weather setup' if this is a new install.")
        }
        return result.standardOutput
    }

    public func isInstalled(shortcutName: String = Self.defaultName) throws -> Bool {
        let result = try runner.run(executable: shortcutsURL, arguments: ["list"])
        guard result.status == 0 else { return false }
        return result.standardOutput.split(separator: "\n").contains { $0 == shortcutName }
    }
}
