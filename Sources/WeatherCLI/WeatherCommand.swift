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
        version: "0.2.0",
        subcommands: [
            All.self, Current.self, Forecast.self, Location.self, Setup.self, Doctor.self,
        ],
        defaultSubcommand: All.self
    )
}

extension WeatherCommand {
    struct All: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Export every Weather.app location and rich cached dataset as JSON."
        )

        @Flag(name: .long, help: "Read immediately without requesting a background refresh.")
        var cached = false

        @Flag(name: .long, help: "Include precise coordinates and address (may prompt once).")
        var includePreciseLocation = false

        @Flag(name: .long, help: "Pretty-print JSON.")
        var pretty = false

        mutating func run() throws {
            var document = try loadWeather(cached: cached)
            if includePreciseLocation {
                let location = try PreciseLocationClient(runner: ProcessRunner()).locate()
                document = document.includingPreciseLocation(location)
            }
            print(try encodeJSON(document, pretty: pretty))
        }
    }

    struct Current: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Show current conditions from the rich Weather.app dataset."
        )

        @Flag(name: .long, help: "Read immediately without requesting a background refresh.")
        var cached = false

        @Flag(name: .long, help: "Use macOS Location Services to identify the current place.")
        var locate = false

        @Option(name: .long, help: "Output format: auto, json, or text.")
        var format: OutputFormat = .auto

        @Flag(name: .long, help: "Pretty-print JSON.")
        var pretty = false

        @Flag(name: .long, help: "Disable ANSI colors.")
        var noColor = false

        mutating func run() throws {
            var document = try loadWeather(cached: cached)
            if locate {
                let location = try PreciseLocationClient(runner: ProcessRunner()).locate()
                document = document.includingPreciseLocation(location)
            }
            guard
                let weather = document.locations.first(where: {
                    $0.location.isCurrentLocation == true
                }) ?? document.locations.first
            else { throw ValidationError("No cached current conditions were found.") }

            let isTerminal = isatty(STDOUT_FILENO) == 1
            let emitsJSON = format == .json || (format == .auto && !isTerminal)
            if emitsJSON {
                let selected = RichWeatherDocument(
                    generatedAt: document.generatedAt,
                    refresh: document.source.refresh,
                    locations: [weather]
                )
                print(try encodeJSON(selected, pretty: pretty))
            } else {
                let hasColor =
                    !noColor && ProcessInfo.processInfo.environment["NO_COLOR"] == nil
                    && isTerminal
                print(RichCurrentRenderer().render(weather, color: hasColor))
            }
        }
    }

    struct Location: ParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "location",
            abstract: "Request precise current location and address from macOS."
        )

        @Flag(name: .long, help: "Pretty-print JSON.")
        var pretty = false

        mutating func run() throws {
            let location = try PreciseLocationClient(runner: ProcessRunner()).locate()
            print(try encodeJSON(location, pretty: pretty))
        }
    }

    struct Forecast: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Search a place through the optional Shortcuts bridge."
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
                print(try encodeJSON(report, pretty: false))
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
            abstract: "Open the optional Apple Weather search shortcut for import."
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
            print("Import 'AppleWeatherCLI', then run: apple-weather doctor")
        }
    }

    struct Doctor: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Check the native Apple Weather bridge."
        )

        mutating func run() throws {
            let shortcutsPath = "/usr/bin/shortcuts"
            let document = try WeatherCacheClient(runner: ProcessRunner()).loadAll()
            print("✓ Weather.app cache readable (\(document.locations.count) locations)")
            if FileManager.default.isExecutableFile(atPath: shortcutsPath),
                try ShortcutClient(runner: ProcessRunner()).isInstalled()
            {
                print("✓ Optional AppleWeatherCLI live-search bridge installed")
            } else {
                print("○ Optional live-search bridge not installed")
            }
            print("Ready. Run: apple-weather")
        }
    }
}

private func loadWeather(cached: Bool) throws -> RichWeatherDocument {
    let client = WeatherCacheClient(runner: ProcessRunner())
    let now = Date.now
    let refresh =
        cached
        ? RichWeatherRefresh(requestedAt: now, outcome: .skipped)
        : try client.refreshAndWait()
    if refresh.outcome == .timedOut {
        fputs(
            "warning: Weather.app did not update before the timeout; returning cached data\n",
            stderr
        )
    }
    return try client.loadAll(refresh: refresh)
}

private func encodeJSON<Value: Encodable>(_ value: Value, pretty: Bool) throws -> String {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting =
        pretty
        ? [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        : [.sortedKeys, .withoutEscapingSlashes]
    return String(decoding: try encoder.encode(value), as: UTF8.self)
}

private struct RichCurrentRenderer {
    func render(_ weather: RichLocationWeather, color: Bool) -> String {
        guard let current = weather.current else { return "Current conditions unavailable" }
        let today = weather.daily.first
        let name = weather.location.name ?? weather.location.formattedAddress ?? "Current Location"
        let condition = humanize(current.condition.name)
        let high = today.map { degrees($0.temperatureMaxCelsius) } ?? "—"
        let low = today.map { degrees($0.temperatureMinCelsius) } ?? "—"
        let rain = today?.precipitationChancePercent ?? 0
        let wind = Int((current.windSpeedMetersPerSecond * 3.6).rounded())
        let warning = weather.alerts.first?.description.map { "⚠︎ \($0)" }
        let lines = [
            name,
            "\(condition)  \(degrees(current.temperatureCelsius))",
            "Feels \(degrees(current.feelsLikeCelsius))  H \(high)  L \(low)",
            "Rain \(rain)%  •  Wind \(wind) km/h  •  Humidity \(current.humidityPercent)%  •  UV \(current.uvIndex)",
            warning,
        ].compactMap { $0 }
        guard color else { return lines.joined(separator: "\n") }
        return "\u{001B}[1;36m\(lines[0])\u{001B}[0m\n" + lines.dropFirst().joined(separator: "\n")
    }

    private func degrees(_ value: Double) -> String {
        "\(Int(value.rounded()))°C"
    }

    private func humanize(_ value: String) -> String {
        value.reduce(into: "") { result, character in
            if character.isUppercase { result.append(" ") }
            result.append(character)
        }.capitalized
    }
}
