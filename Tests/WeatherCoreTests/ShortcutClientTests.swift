import Foundation
import Testing

@testable import WeatherCore

private final class RecordingRunner: CommandRunning, @unchecked Sendable {
    private let result: CommandResult
    private(set) var arguments: [String] = []

    init(result: CommandResult) { self.result = result }

    func run(executable _: URL, arguments: [String]) throws -> CommandResult {
        self.arguments = arguments
        return result
    }
}

@Suite("Shortcuts bridge", .serialized)
struct ShortcutClientTests {
    @Test("Runs the bundled shortcut without input for current location")
    func currentLocationArguments() throws {
        let runner = RecordingRunner(
            result: CommandResult(status: 0, standardOutput: "payload", standardError: "")
        )
        let output = try ShortcutClient(runner: runner).fetch(location: nil)

        #expect(output == "payload")
        #expect(runner.arguments == ["run", "apple-weather-cli"])
    }

    @Test("Passes a requested location as a temporary text file")
    func customLocationArguments() throws {
        let runner = RecordingRunner(
            result: CommandResult(status: 0, standardOutput: "payload", standardError: "")
        )
        _ = try ShortcutClient(runner: runner).fetch(location: "Sunmere, ON")

        #expect(runner.arguments.prefix(3) == ["run", "apple-weather-cli", "--input-path"])
        #expect(runner.arguments.count == 4)
        #expect(!FileManager.default.fileExists(atPath: runner.arguments[3]))
    }

    @Test("Adds an actionable hint when Shortcuts fails")
    func failureHint() {
        let runner = RecordingRunner(
            result: CommandResult(
                status: 1, standardOutput: "", standardError: "Shortcut not found")
        )

        #expect(throws: ShortcutClient<RecordingRunner>.ClientError.self) {
            _ = try ShortcutClient(runner: runner).fetch(location: nil)
        }
    }

    @Test("Checks exact shortcut names")
    func installedShortcut() throws {
        let runner = RecordingRunner(
            result: CommandResult(
                status: 0,
                standardOutput: "apple-weather-cli\nSomething Else\n",
                standardError: ""
            )
        )
        #expect(try ShortcutClient(runner: runner).isInstalled())
    }
}
