import Foundation

public struct PreciseLocation: Codable, Sendable {
    public let latitude: Double
    public let longitude: Double
    public let altitudeMeters: Double
    public let horizontalAccuracyMeters: Double
    public let measuredAt: Date
    public let formattedAddress: String?
    public let street: String?
    public let city: String?
    public let region: String?
    public let postalCode: String?
    public let country: String?
    public let countryCode: String?
    public let timeZone: String?

    public init(
        latitude: Double,
        longitude: Double,
        altitudeMeters: Double,
        horizontalAccuracyMeters: Double,
        measuredAt: Date,
        formattedAddress: String?,
        street: String?,
        city: String?,
        region: String?,
        postalCode: String?,
        country: String?,
        countryCode: String?,
        timeZone: String? = nil
    ) {
        self.latitude = latitude
        self.longitude = longitude
        self.altitudeMeters = altitudeMeters
        self.horizontalAccuracyMeters = horizontalAccuracyMeters
        self.measuredAt = measuredAt
        self.formattedAddress = formattedAddress
        self.street = street
        self.city = city
        self.region = region
        self.postalCode = postalCode
        self.country = country
        self.countryCode = countryCode
        self.timeZone = timeZone
    }
}

public struct PreciseLocationClient<Runner: CommandRunning>: Sendable {
    public enum LocationError: Error, LocalizedError {
        case helperMissing
        case helperFailed(String)

        public var errorDescription: String? {
            switch self {
            case .helperMissing:
                "The location helper is not installed. Run: make install"
            case .helperFailed(let message):
                message
            }
        }
    }

    private let runner: Runner
    private let cacheURL: URL
    private let legacyCacheURL: URL

    public init(runner: Runner) {
        self.runner = runner
        cacheURL = Self.defaultCacheURL
        legacyCacheURL = Self.defaultLegacyCacheURL
    }

    init(runner: Runner, cacheURL: URL, legacyCacheURL: URL) {
        self.runner = runner
        self.cacheURL = cacheURL
        self.legacyCacheURL = legacyCacheURL
    }

    public func locate(
        includeAddress: Bool = true,
        appURL: URL? = nil,
        maxAge: TimeInterval = 300
    ) throws -> PreciseLocation {
        if appURL == nil, maxAge > 0, let cached = cachedLocation(maxAge: maxAge) {
            return cached
        }
        let location = try request(
            arguments: includeAddress ? [] : ["--no-geocode"], appURL: appURL)
        if appURL == nil { cache(location) }
        return location
    }

    public func reverseGeocode(
        latitude: Double,
        longitude: Double,
        appURL: URL? = nil
    ) throws -> PreciseLocation {
        try request(
            arguments: ["--latitude", String(latitude), "--longitude", String(longitude)],
            appURL: appURL
        )
    }

    public func geocode(_ place: String, appURL: URL? = nil) throws -> PreciseLocation {
        guard !place.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw LocationError.helperFailed("A city or address is required.")
        }
        return try request(arguments: ["--place", place], appURL: appURL)
    }

    public func lastKnownLocation() throws -> PreciseLocation {
        guard let cached = cachedLocation(maxAge: .infinity) else {
            throw LocationError.helperFailed(
                "No saved current location is available. Run 'apple-weather current' once first."
            )
        }
        return cached
    }

    private func request(arguments: [String], appURL: URL?) throws -> PreciseLocation {
        let appURL = try appURL ?? installedAppURL()
        let directory = FileManager.default.temporaryDirectory.appending(
            path: "apple-weather-location-\(UUID().uuidString)", directoryHint: .isDirectory
        )
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let output = directory.appending(path: "location.json")

        let result = try runner.run(
            executable: URL(fileURLWithPath: "/usr/bin/open"),
            arguments: ["-W", "-n", appURL.path, "--args", "--output", output.path] + arguments
        )
        guard result.status == 0, let data = try? Data(contentsOf: output) else {
            let detail = result.standardError.trimmingCharacters(in: .whitespacesAndNewlines)
            throw LocationError.helperFailed(
                detail.isEmpty ? "The location helper did not return a location." : detail
            )
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let response = try decoder.decode(Response.self, from: data)
        if let location = response.location { return location }
        throw LocationError.helperFailed(response.error ?? "Current location is unavailable.")
    }

    private func installedAppURL() throws -> URL {
        if let override = ProcessInfo.processInfo.environment["APPLE_WEATHER_LOCATION_APP"] {
            return URL(fileURLWithPath: override)
        }
        let executable =
            Bundle.main.executableURL
            ?? URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
        let prefix = executable.deletingLastPathComponent().deletingLastPathComponent()
        let candidates = [
            prefix.appending(
                path: "libexec/apple-weather/AppleWeatherLocation.app", directoryHint: .isDirectory),
            URL(
                fileURLWithPath:
                    "/opt/homebrew/libexec/apple-weather/AppleWeatherLocation.app"
            ),
            URL(
                fileURLWithPath:
                    "/usr/local/libexec/apple-weather/AppleWeatherLocation.app"
            ),
        ]
        guard let app = candidates.first(where: { FileManager.default.fileExists(atPath: $0.path) })
        else { throw LocationError.helperMissing }
        return app
    }

    private func cachedLocation(maxAge: TimeInterval) -> PreciseLocation? {
        for url in [cacheURL, legacyCacheURL] {
            guard
                let data = try? Data(contentsOf: url),
                let value = try? Self.decoder.decode(CachedLocation.self, from: data),
                Date.now.timeIntervalSince(value.cachedAt) >= 0,
                Date.now.timeIntervalSince(value.cachedAt) <= maxAge
            else { continue }
            if url == legacyCacheURL { cache(value) }
            return value.location
        }
        return nil
    }

    private func cache(_ location: PreciseLocation) {
        cache(CachedLocation(cachedAt: .now, location: location))
    }

    private func cache(_ value: CachedLocation) {
        let directory = cacheURL.deletingLastPathComponent()
        guard
            (try? FileManager.default.createDirectory(
                at: directory, withIntermediateDirectories: true)) != nil,
            let data = try? Self.encoder.encode(value)
        else { return }
        guard (try? data.write(to: cacheURL, options: .atomic)) != nil else { return }
        try? FileManager.default.setAttributes(
            [.posixPermissions: 0o600], ofItemAtPath: cacheURL.path)
    }

    private static var defaultCacheURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appending(path: "com.joelthecoder.weathercli/location.json")
    }

    private static var defaultLegacyCacheURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appending(path: "dev.joel.apple-weather/location.json")
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    private struct CachedLocation: Codable {
        let cachedAt: Date
        let location: PreciseLocation
    }

    private struct Response: Decodable {
        let location: PreciseLocation?
        let error: String?
    }
}
