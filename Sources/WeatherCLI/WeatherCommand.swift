import ArgumentParser
import Darwin
import Foundation
import WeatherCore

@main
struct WeatherCommand: ParsableCommand {
    enum OutputFormat: String, CaseIterable, ExpressibleByArgument {
        case auto
        case json
        case text
    }

    static let configuration = CommandConfiguration(
        commandName: "apple-weather",
        abstract: "Apple Weather in your terminal—no API key required.",
        version: "0.1.0",
        subcommands: [Forecast.self, Setup.self, Doctor.self],
        defaultSubcommand: Forecast.self
    )
}

extension WeatherCommand {
    struct Forecast: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Fetch current conditions from Apple Weather."
        )

        @Argument(help: "A city or address. Uses Current Location when omitted.")
        var location: String?

        @Option(name: .long, help: "Output format: auto, json, or text.")
        var format: OutputFormat = .auto

        @Flag(name: .long, help: "Emit JSON (shorthand for --format json).")
        var json = false

        @Flag(name: .long, help: "Disable ANSI colors.")
        var noColor = false

        mutating func run() throws {
            let client = ShortcutClient(runner: ProcessRunner())
            let payload = try client.fetch(location: location)
            let report = try PayloadParser().parse(payload)

            let isTerminal = isatty(STDOUT_FILENO) == 1
            let emitsJSON = json || format == .json || (format == .auto && !isTerminal)
            if emitsJSON {
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
                let data = try encoder.encode(report)
                print(String(decoding: data, as: UTF8.self))
            } else {
                let hasColor =
                    !noColor && ProcessInfo.processInfo.environment["NO_COLOR"] == nil
                    && isTerminal
                print(ReportRenderer().render(report, color: hasColor))
            }
        }
    }

    struct Setup: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Open the bundled Apple Weather shortcut for import."
        )

        mutating func run() throws {
            guard
                let resource = Bundle.module.url(
                    forResource: "AppleWeatherCLI", withExtension: "shortcut"
                )
            else {
                throw ValidationError("The bundled shortcut is missing. Reinstall apple-weather.")
            }

            let result = try ProcessRunner().run(
                executable: URL(fileURLWithPath: "/usr/bin/open"), arguments: [resource.path]
            )
            guard result.status == 0 else {
                throw ValidationError("Could not open the shortcut in Shortcuts.app.")
            }
            print("Import 'Apple Weather CLI', then run: apple-weather doctor")
        }
    }

    struct Doctor: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Check the native Apple Weather bridge."
        )

        mutating func run() throws {
            let shortcutsPath = "/usr/bin/shortcuts"
            guard FileManager.default.isExecutableFile(atPath: shortcutsPath) else {
                throw ValidationError("macOS Shortcuts is unavailable at \(shortcutsPath).")
            }

            let installed = try ShortcutClient(runner: ProcessRunner()).isInstalled()
            guard installed else {
                throw ValidationError(
                    "'Apple Weather CLI' is not installed. Run: apple-weather setup"
                )
            }
            print("✓ Shortcuts CLI available")
            print("✓ Apple Weather CLI shortcut installed")
            print("Ready. Run: apple-weather")
        }
    }
}
