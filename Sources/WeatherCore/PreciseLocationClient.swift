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

    public init(runner: Runner) {
        self.runner = runner
    }

    public func locate(includeAddress: Bool = true, appURL: URL? = nil) throws -> PreciseLocation {
        try request(arguments: includeAddress ? [] : ["--no-geocode"], appURL: appURL)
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

    private struct Response: Decodable {
        let location: PreciseLocation?
        let error: String?
    }
}
