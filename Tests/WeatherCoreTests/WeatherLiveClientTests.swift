import Foundation
import Testing

@testable import WeatherCore

private final class LiveRecordingRunner: CommandRunning, @unchecked Sendable {
    private let result: CommandResult
    private(set) var executable: URL?
    private(set) var arguments: [String] = []

    init(result: CommandResult) {
        self.result = result
    }

    func run(executable: URL, arguments: [String]) throws -> CommandResult {
        self.executable = executable
        self.arguments = arguments
        return result
    }
}

@Suite("Live WeatherKit bridge")
struct WeatherLiveClientTests {
    @Test("Skips the signed host when there are no locations")
    func emptyInput() throws {
        let runner = LiveRecordingRunner(
            result: CommandResult(status: 0, standardOutput: "", standardError: "")
        )

        let result = try WeatherLiveClient(runner: runner).refresh([])

        #expect(result.isEmpty)
        #expect(runner.executable == nil)
    }

    @Test("Runs the bundled script through xcrun swift with requested coordinates")
    func signedHostArguments() {
        let runner = LiveRecordingRunner(
            result: CommandResult(
                status: 1,
                standardOutput: "",
                standardError: "authorization unavailable"
            )
        )

        #expect(throws: WeatherLiveClient<LiveRecordingRunner>.LiveError.self) {
            _ = try WeatherLiveClient(runner: runner).refresh(
                [place],
                at: [(46.230, -80.670)]
            )
        }
        #expect(runner.executable?.path == "/usr/bin/xcrun")
        #expect(runner.arguments.first == "swift")
        #expect(runner.arguments.suffix(2) == ["46.23", "-80.67"])
        #expect(!runner.arguments.contains("open"))
        #expect(!runner.arguments.contains("weather://"))
    }

    @Test("Fetches a new location without a Weather.app cache record")
    func uncachedLocationArguments() {
        let runner = LiveRecordingRunner(
            result: CommandResult(
                status: 1,
                standardOutput: "",
                standardError: "authorization unavailable"
            )
        )

        #expect(throws: WeatherLiveClient<LiveRecordingRunner>.LiveError.self) {
            _ = try WeatherLiveClient(runner: runner).fetch(location: place.location)
        }
        #expect(runner.arguments.suffix(2) == ["46.123", "-80.568"])
    }

    @Test("Process runner drains large standard output without blocking")
    func largeOutput() throws {
        let result = try ProcessRunner().run(
            executable: URL(fileURLWithPath: "/usr/bin/awk"),
            arguments: ["BEGIN { for (i = 0; i < 200000; i++) printf \"x\" }"]
        )

        #expect(result.status == 0)
        #expect(result.standardOutput.utf8.count == 200_000)
        #expect(result.standardError.isEmpty)
    }

    @Test("Process runner terminates a command when its deadline expires")
    func processTimeout() {
        let started = ContinuousClock.now

        do {
            _ = try ProcessRunner(timeout: 0.1).run(
                executable: URL(fileURLWithPath: "/bin/sleep"),
                arguments: ["30"]
            )
            Issue.record("Expected the command to time out")
        } catch let error as ProcessRunnerError {
            #expect(error == .timedOut(0.1))
        } catch {
            Issue.record("Unexpected error: \(error)")
        }

        #expect(started.duration(to: .now) < .seconds(2))
    }

    @Test("Normalizes WeatherKit pollutant storage into display units")
    func pollutantUnits() {
        let gas = WeatherKitPollutantNormalizer.normalize(amount: 20_815.5, displayUnit: "ppb")
        let particles = WeatherKitPollutantNormalizer.normalize(
            amount: 0.004061,
            displayUnit: "microgramsPerM3"
        )

        #expect(abs(gas.0 - 20.8155) < 0.000_001)
        #expect(gas.1.name == "partsPerBillion")
        #expect(abs(particles.0 - 4.061) < 0.000_001)
        #expect(particles.1.name == "microgramsPerCubicMeter")
        #expect(WeatherKitPollutantNormalizer.primaryName(nil) == "notAvailable")
    }

    private var place: RichLocationWeather {
        RichLocationWeather(
            location: RichLocation(
                name: "Sunmere",
                secondaryName: nil,
                formattedAddress: nil,
                countryCode: "CA",
                timeZone: "America/Toronto",
                latitude: 46.123,
                longitude: -80.568,
                isCurrentLocation: nil
            ),
            fetchedAt: nil,
            expiresAt: nil,
            current: nil,
            airQuality: nil,
            alerts: [],
            hourly: [],
            daily: [],
            nextHour: nil,
            dataNotice: nil
        )
    }
}
