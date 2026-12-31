import ArgumentParser
import Foundation
import WeatherCore

#if os(Linux)
    import Glibc
#else
    import Darwin
#endif

@main
struct WeatherCommand: ParsableCommand {
    enum OutputFormat: String, CaseIterable, ExpressibleByArgument {
        case auto
        case json
        case text
    }

    enum UnitSystem: String, CaseIterable, ExpressibleByArgument {
        case auto
        case metric
        case imperial

        var weatherUnits: WeatherUnitSystem {
            switch self {
            case .auto: .auto
            case .metric: .metric
            case .imperial: .imperial
            }
        }
    }

    static let configuration = CommandConfiguration(
        commandName: "apple-weather",
        abstract: "Apple Weather in your terminal—no API key required.",
        version: "0.8.0",
        subcommands: [
            Current.self, Locations.self, Show.self, All.self, At.self, Forecast.self,
            Location.self, Schema.self, Doctor.self,
        ],
        defaultSubcommand: Current.self
    )

    struct CacheOptions: ParsableArguments {
        @Flag(name: [.short, .long], help: "Read Weather.app's cache without a live request.")
        var cached = false

        @Flag(name: [.short, .long], help: "Pretty-print JSON.")
        var pretty = false
    }

    struct DetailOptions: ParsableArguments {
        @OptionGroup var cache: CacheOptions

        @Flag(name: [.short, .long], help: "Return the complete unprojected location payload.")
        var full = false

        @Option(name: .long, help: "Include this many hourly forecast records.")
        var hourly = 0

        @Option(name: .long, help: "Include this many daily forecast records.")
        var daily = 0

        @Option(name: .long, help: "Include this many next-hour minute records.")
        var minutes = 0

        @Flag(name: .long, help: "Include complete alert records.")
        var alerts = false

        @Option(
            name: .long,
            help:
                "Return only comma-separated JSON sections: location,current,today,air-quality,alerts,alert-details,hourly,daily,next-hour."
        )
        var include: String?

        @Option(name: .long, help: "Output format: auto, json, or text.")
        var format: OutputFormat = .auto

        @Option(name: .long, help: "Text display units: auto, metric, or imperial.")
        var units: UnitSystem = .auto

        @Flag(name: .long, help: "Disable ANSI colors in text output.")
        var noColor = false

        mutating func validate() throws {
            guard hourly >= 0, daily >= 0, minutes >= 0 else {
                throw ValidationError("Forecast counts cannot be negative.")
            }
            if include != nil, full {
                throw ValidationError("Use either --include or --full, not both.")
            }
            if include != nil, format == .text {
                throw ValidationError(
                    "--include produces JSON and cannot be used with --format text.")
            }
            _ = try selectedSections()
        }

        func selectedSections() throws -> Set<WeatherSection>? {
            guard let include else { return nil }
            let names = include.split(separator: ",", omittingEmptySubsequences: false).map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            guard !names.isEmpty, names.allSatisfy({ !$0.isEmpty }) else {
                throw ValidationError("--include requires one or more section names.")
            }

            var sections: Set<WeatherSection> = []
            for name in names {
                guard let section = WeatherSection(rawValue: name) else {
                    let choices = WeatherSection.allCases.map(\.rawValue).joined(separator: ",")
                    throw ValidationError(
                        "Unknown include section '\(name)'. Available sections: \(choices)."
                    )
                }
                sections.insert(section)
            }
            return sections
        }
    }
}

extension WeatherCommand {
    struct Current: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Show a compact current-location forecast (default)."
        )

        @OptionGroup var options: DetailOptions

        @Flag(
            name: .long,
            inversion: .prefixedNo,
            help: "Use Location Services to select and refresh the current place."
        )
        var locate = true

        @Flag(name: .long, help: "Ignore the five-minute current-location cache.")
        var freshLocation = false

        mutating func run() throws {
            if options.cache.cached {
                var document = try loadCachedWeather(options.cache)
                if locate {
                    let precise = try PreciseLocationClient(runner: ProcessRunner()).locate(
                        maxAge: freshLocation ? 0 : 300)
                    document = document.includingPreciseLocation(precise)
                }
                let selected = try selectWeather(in: document)
                try emitDetail(selected, from: document, options: options)
                return
            }

            let locationClient = PreciseLocationClient(runner: ProcessRunner())
            let precise: PreciseLocation
            if locate {
                precise = try locationClient.locate(maxAge: freshLocation ? 0 : 300)
            } else {
                precise = try locationClient.lastKnownLocation()
            }
            let (document, weather) = try liveWeather(at: precise, isCurrentLocation: true)
            try emitDetail(weather, from: document, options: options)
        }
    }

    struct Locations: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "List cached Weather.app places and stable coordinate IDs."
        )

        @OptionGroup var cache: CacheOptions

        @Option(name: .long, help: "Output format: auto, json, or text.")
        var format: OutputFormat = .auto

        mutating func run() throws {
            let document = try loadCachedWeather(cache)
            let index = document.locationIndex()
            let isTerminal = isatty(STDOUT_FILENO) == 1
            if format == .text || (format == .auto && isTerminal) {
                print(LocationIndexRenderer().render(index.locations))
            } else {
                print(try encodeJSON(index, pretty: cache.pretty))
            }
        }
    }

    struct Show: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Show one cached place by name, ID, or nearby coordinates."
        )

        @Argument(help: "Cached place name or ID from 'apple-weather locations'.")
        var place: String?

        @Option(name: [.customLong("lat"), .long], help: "Latitude of a cached place.")
        var latitude: Double?

        @Option(name: [.customLong("lon"), .long], help: "Longitude of a cached place.")
        var longitude: Double?

        @OptionGroup var options: DetailOptions

        mutating func run() throws {
            let cached = try loadCachedWeather(options.cache)
            let selected = try selectWeather(
                in: cached,
                query: place,
                latitude: latitude,
                longitude: longitude
            )
            let document = try refreshing([selected], from: cached, options: options.cache)
            guard let weather = document.locations.first else {
                throw ValidationError("No weather location was selected.")
            }
            try emitDetail(weather, from: document, options: options)
        }
    }

    struct All: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Export compact summaries for every cached place."
        )

        @OptionGroup var cache: CacheOptions

        @Flag(name: [.short, .long], help: "Return the complete unprojected payloads.")
        var full = false

        @Flag(name: .long, help: "Write one location per line for streaming consumers.")
        var jsonl = false

        @Flag(name: .long, help: "Add an opt-in precise address to the nearest place.")
        var includePreciseLocation = false

        mutating func run() throws {
            var document = try loadWeather(cache)
            if includePreciseLocation {
                let precise = try PreciseLocationClient(runner: ProcessRunner()).locate()
                document = document.includingPreciseLocation(precise)
            }

            if jsonl {
                let values: [any Encodable] =
                    full
                    ? document.locations.map { $0 as any Encodable }
                    : document.locations.map { $0.summary as any Encodable }
                for value in values {
                    print(try encodeJSON(AnyEncodable(value), pretty: false))
                }
            } else if full {
                print(try encodeJSON(document, pretty: cache.pretty))
            } else {
                print(try encodeJSON(document.summarized(), pretty: cache.pretty))
            }
        }
    }

    struct At: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Fetch an uncached coordinate through native geocoding and WeatherKit."
        )

        @Argument(
            help: "Comma-separated latitude, longitude; quote the pair when it contains a space."
        )
        var coordinate: String

        @Option(name: .long, help: "Output format: auto, json, or text.")
        var format: OutputFormat = .auto

        @Flag(name: [.short, .long], help: "Pretty-print JSON.")
        var pretty = false

        @Flag(name: .long, help: "Disable ANSI colors.")
        var noColor = false

        mutating func validate() throws {
            guard let (latitude, longitude) = parsedCoordinate else {
                throw ValidationError(
                    "Use latitude, longitude, for example '48.857, 2.352'."
                )
            }
            guard (-90...90).contains(latitude) else {
                throw ValidationError("Latitude must be between -90 and 90.")
            }
            guard (-180...180).contains(longitude) else {
                throw ValidationError("Longitude must be between -180 and 180.")
            }
        }

        mutating func run() throws {
            guard let (latitude, longitude) = parsedCoordinate else {
                throw ValidationError(
                    "Use latitude, longitude, for example '48.857, 2.352'."
                )
            }
            let geocode = try PreciseLocationClient(runner: ProcessRunner()).reverseGeocode(
                latitude: latitude,
                longitude: longitude
            )
            let (document, weather) = try liveWeather(at: geocode, isCurrentLocation: false)
            try emitLiveDetail(
                weather,
                from: document,
                format: format,
                pretty: pretty,
                noColor: noColor
            )
        }

        private var parsedCoordinate: (Double, Double)? {
            let parts = coordinate.split(separator: ",", omittingEmptySubsequences: false)
            guard
                parts.count == 2,
                let latitude = Double(parts[0].trimmingCharacters(in: .whitespaces)),
                let longitude = Double(parts[1].trimmingCharacters(in: .whitespaces))
            else { return nil }
            return (latitude, longitude)
        }
    }

    struct Forecast: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Fetch an uncached city or address through native geocoding and WeatherKit."
        )

        @Argument(help: "A city or address. Uses Current Location when omitted.")
        var location: String?

        @Option(name: .long, help: "Output format: auto, json, or text.")
        var format: OutputFormat = .auto

        @Flag(name: .long, help: "Emit JSON (shorthand for --format json).")
        var json = false

        @Flag(name: [.short, .long], help: "Pretty-print JSON.")
        var pretty = false

        @Flag(name: .long, help: "Disable ANSI colors.")
        var noColor = false

        mutating func run() throws {
            let locationClient = PreciseLocationClient(runner: ProcessRunner())
            let resolved =
                try location.map { try locationClient.geocode($0) }
                ?? locationClient.locate()
            let (document, weather) = try liveWeather(
                at: resolved,
                isCurrentLocation: location == nil
            )
            try emitLiveDetail(
                weather,
                from: document,
                format: json ? .json : format,
                pretty: pretty,
                noColor: noColor,
                hourly: 24,
                daily: 10,
                minutes: 12,
                alerts: true
            )
        }
    }

    struct Location: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Request precise current location and address from macOS."
        )

        @Flag(name: [.short, .long], help: "Pretty-print JSON.")
        var pretty = false

        mutating func run() throws {
            let location = try PreciseLocationClient(runner: ProcessRunner()).locate()
            print(try encodeJSON(location, pretty: pretty))
        }
    }

    struct Schema: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Print the bundled JSON Schema for schema-v4 command output."
        )

        mutating func run() throws {
            guard
                let resource = Bundle.module.url(forResource: "schema-v4", withExtension: "json")
            else { throw ValidationError("The bundled JSON Schema is missing.") }
            print(try String(contentsOf: resource, encoding: .utf8), terminator: "")
        }
    }

    struct Doctor: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Check the native Apple Weather bridge."
        )

        mutating func run() throws {
            let location = try PreciseLocationClient(runner: ProcessRunner()).reverseGeocode(
                latitude: 39.7392,
                longitude: -104.9903
            )
            print("✓ Native macOS geocoding available")
            _ = try WeatherLiveClient(runner: ProcessRunner(timeout: 30)).fetch(
                location: richLocation(from: location, isCurrentLocation: false)
            )
            print("✓ Public WeatherKit live service reachable")
            if let cached = try? WeatherCacheClient().loadAll() {
                print("✓ Optional Weather.app cache readable (\(cached.locations.count) locations)")
            } else {
                print("○ Optional Weather.app cache unavailable; live commands are unaffected")
            }
            print("Ready. Run: apple-weather current")
        }
    }
}

private func loadWeather(_ options: WeatherCommand.CacheOptions) throws -> RichWeatherDocument {
    let cached = try loadCachedWeather(options)
    return try refreshing(cached.locations, from: cached, options: options)
}

private func loadCachedWeather(
    _ options: WeatherCommand.CacheOptions
) throws -> RichWeatherDocument {
    let now = Date.now
    return try WeatherCacheClient().loadAll(
        refresh: RichWeatherRefresh(requestedAt: now, outcome: .skipped)
    )
}

private func refreshing(
    _ locations: [RichLocationWeather],
    from cached: RichWeatherDocument,
    options: WeatherCommand.CacheOptions,
    at coordinates: [(latitude: Double, longitude: Double)]? = nil
) throws -> RichWeatherDocument {
    guard !options.cached else {
        return RichWeatherDocument(refresh: cached.source.refresh, locations: locations)
    }
    let now = Date.now
    let live = try WeatherLiveClient(runner: ProcessRunner(timeout: 30)).refreshResult(
        locations, at: coordinates)
    return RichWeatherDocument(
        refresh: RichWeatherRefresh(requestedAt: now, outcome: .updated),
        transport: "Public WeatherKit live service + optional Weather.app cache enrichment",
        attribution: live.attribution,
        locations: live.locations
    )
}

private func liveWeather(
    at precise: PreciseLocation,
    isCurrentLocation: Bool
) throws -> (RichWeatherDocument, RichLocationWeather) {
    let requestedAt = Date.now
    let live = try WeatherLiveClient(runner: ProcessRunner(timeout: 30)).fetchResult(
        location: richLocation(from: precise, isCurrentLocation: isCurrentLocation)
    )
    guard let weather = live.locations.first else {
        throw WeatherLiveClient<ProcessRunner>.LiveError.incompleteResponse
    }
    let document = RichWeatherDocument(
        refresh: RichWeatherRefresh(requestedAt: requestedAt, outcome: .updated),
        transport: "Public WeatherKit live service",
        isPrivateImplementation: false,
        attribution: live.attribution,
        locations: [weather]
    )
    return (document, weather)
}

private func richLocation(
    from precise: PreciseLocation,
    isCurrentLocation: Bool
) -> RichLocation {
    RichLocation(
        name: precise.city ?? precise.formattedAddress,
        secondaryName: precise.region,
        formattedAddress: precise.formattedAddress,
        street: precise.street,
        city: precise.city,
        region: precise.region,
        postalCode: precise.postalCode,
        country: precise.country,
        countryCode: precise.countryCode,
        timeZone: precise.timeZone,
        latitude: precise.latitude,
        longitude: precise.longitude,
        isCurrentLocation: isCurrentLocation
    )
}

private func selectWeather(
    in document: RichWeatherDocument,
    query: String? = nil,
    latitude: Double? = nil,
    longitude: Double? = nil
) throws -> RichLocationWeather {
    guard (latitude == nil) == (longitude == nil) else {
        throw ValidationError("Use --lat and --lon together.")
    }

    if let latitude, let longitude {
        guard (-90...90).contains(latitude), (-180...180).contains(longitude) else {
            throw ValidationError("Coordinates are outside the valid latitude/longitude range.")
        }
        guard
            let match = document.locations.min(by: {
                distanceSquared($0.location, latitude: latitude, longitude: longitude)
                    < distanceSquared($1.location, latitude: latitude, longitude: longitude)
            }),
            distanceSquared(match.location, latitude: latitude, longitude: longitude) < 0.000_4
        else {
            throw ValidationError(
                "No cached place is near those coordinates. Use: apple-weather at '\(latitude),\(longitude)'"
            )
        }
        return match
    }

    if let query, !query.isEmpty {
        let normalized = query.folding(
            options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        let matches = document.locations.filter { weather in
            if weather.locationID == query { return true }
            return [weather.location.name, weather.location.secondaryName]
                .compactMap { $0 }
                .map {
                    $0.folding(
                        options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
                }
                .contains { $0 == normalized || $0.contains(normalized) }
        }
        guard !matches.isEmpty else {
            throw ValidationError(
                "No cached place matches '\(query)'. Run 'apple-weather locations' or use 'forecast'."
            )
        }
        guard matches.count == 1 else {
            let choices = matches.map { "\($0.location.name ?? "Unknown") [\($0.locationID)]" }
                .joined(separator: ", ")
            throw ValidationError("That place is ambiguous: \(choices)")
        }
        return matches[0]
    }

    guard
        let current = document.locations.first(where: {
            $0.location.isCurrentLocation == true
        }) ?? document.locations.first
    else { throw ValidationError("No cached weather locations were found.") }
    return current
}

private func emitDetail(
    _ weather: RichLocationWeather,
    from document: RichWeatherDocument,
    options: WeatherCommand.DetailOptions
) throws {
    let isTerminal = isatty(STDOUT_FILENO) == 1
    let selectedSections = try options.selectedSections()
    if options.format == .text
        || (options.format == .auto && isTerminal && selectedSections == nil)
    {
        let hasColor =
            !options.noColor && ProcessInfo.processInfo.environment["NO_COLOR"] == nil
            && isTerminal
        print(
            RichCurrentRenderer().render(
                weather,
                color: hasColor,
                units: options.units.weatherUnits,
                attribution: document.source.attribution
            )
        )
    } else if options.full {
        let selected = RichWeatherDocument(
            generatedAt: document.generatedAt,
            refresh: document.source.refresh,
            transport: document.source.transport,
            isPrivateImplementation: document.source.isPrivateImplementation,
            attribution: document.source.attribution,
            locations: [weather]
        )
        print(try encodeJSON(selected, pretty: options.cache.pretty))
    } else if var selectedSections {
        if options.hourly > 0 { selectedSections.insert(.hourly) }
        if options.daily > 0 { selectedSections.insert(.daily) }
        if options.minutes > 0 { selectedSections.insert(.nextHour) }
        if options.alerts { selectedSections.insert(.alertDetails) }

        let selection = document.selection(
            for: weather,
            sections: selectedSections,
            hourlyCount: options.hourly > 0 ? options.hourly : 6,
            dailyCount: options.daily > 0 ? options.daily : 3,
            minuteCount: options.minutes > 0 ? options.minutes : 12
        )
        print(try encodeJSON(selection, pretty: options.cache.pretty))
    } else {
        let detail = document.detail(
            for: weather,
            hourlyCount: options.hourly,
            dailyCount: options.daily,
            minuteCount: options.minutes,
            includeAlerts: options.alerts
        )
        print(try encodeJSON(detail, pretty: options.cache.pretty))
    }
}

private func emitLiveDetail(
    _ weather: RichLocationWeather,
    from document: RichWeatherDocument,
    format: WeatherCommand.OutputFormat,
    pretty: Bool,
    noColor: Bool,
    hourly: Int = 0,
    daily: Int = 0,
    minutes: Int = 0,
    alerts: Bool = false
) throws {
    let isTerminal = isatty(STDOUT_FILENO) == 1
    if format == .text || (format == .auto && isTerminal) {
        let hasColor =
            !noColor && ProcessInfo.processInfo.environment["NO_COLOR"] == nil && isTerminal
        print(
            RichCurrentRenderer().render(
                weather,
                color: hasColor,
                attribution: document.source.attribution
            )
        )
    } else {
        let detail = document.detail(
            for: weather,
            hourlyCount: hourly,
            dailyCount: daily,
            minuteCount: minutes,
            includeAlerts: alerts
        )
        print(try encodeJSON(detail, pretty: pretty))
    }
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

private struct AnyEncodable: Encodable {
    let value: any Encodable

    init(_ value: any Encodable) { self.value = value }

    func encode(to encoder: Encoder) throws {
        try value.encode(to: encoder)
    }
}

private func distanceSquared(
    _ location: RichLocation,
    latitude: Double,
    longitude: Double
) -> Double {
    let latitudeDelta = location.latitude - latitude
    let longitudeDelta = location.longitude - longitude
    return (latitudeDelta * latitudeDelta) + (longitudeDelta * longitudeDelta)
}

private struct LocationIndexRenderer {
    func render(_ locations: [WeatherLocationIndexEntry]) -> String {
        let rows = locations.map { location in
            [
                location.id,
                location.name ?? "Unknown",
                location.hasCurrentConditions ? "yes" : "no",
                String(location.alertCount),
            ]
        }
        let header = ["ID", "PLACE", "CURRENT", "ALERTS"]
        let widths = header.indices.map { column in
            ([header[column]] + rows.map { $0[column] }).map(\.count).max() ?? 0
        }
        return ([header] + rows).enumerated().map { index, row in
            row.enumerated().map { column, value in
                column == row.indices.last
                    ? value
                    : value.padding(toLength: widths[column] + 2, withPad: " ", startingAt: 0)
            }.joined()
                + (index == 0
                    ? "\n" + widths.map { String(repeating: "─", count: $0) + "  " }.joined() : "")
        }.joined(separator: "\n")
    }
}

private struct RichCurrentRenderer {
    func render(
        _ weather: RichLocationWeather,
        color: Bool,
        units: WeatherUnitSystem = .auto,
        attribution: RichWeatherAttribution = .appleWeather
    ) -> String {
        guard let current = weather.current else { return "Current conditions unavailable" }
        let today = weather.daily.first
        let name = weather.location.name ?? weather.location.formattedAddress ?? "Current Location"
        let condition = humanize(current.condition.name)
        let formatter = WeatherUnitFormatter(units: units)
        let high = today.map { formatter.temperature(celsius: $0.temperatureMaxCelsius) } ?? "—"
        let low = today.map { formatter.temperature(celsius: $0.temperatureMinCelsius) } ?? "—"
        let rain = today?.precipitationChancePercent ?? 0
        let warning = weather.alerts.first?.description.map { "⚠︎ \($0)" }
        let lines = [
            name,
            "\(current.condition.artwork.emoji) \(condition)  \(formatter.temperature(celsius: current.temperatureCelsius))",
            "Feels \(formatter.temperature(celsius: current.feelsLikeCelsius))  H \(high)  L \(low)",
            "Rain \(rain)%  •  Wind \(formatter.windSpeed(metersPerSecond: current.windSpeedMetersPerSecond))  •  Humidity \(current.humidityPercent)%  •  UV \(current.uvIndex)",
            warning,
            "\(attribution.serviceName) · \(attribution.legalPageURL)",
        ].compactMap { $0 }
        guard color else { return lines.joined(separator: "\n") }
        return "\u{001B}[1;36m\(lines[0])\u{001B}[0m\n" + lines.dropFirst().joined(separator: "\n")
    }

    private func humanize(_ value: String) -> String {
        value.reduce(into: "") { result, character in
            if character.isUppercase { result.append(" ") }
            result.append(character)
        }.capitalized
    }
}
