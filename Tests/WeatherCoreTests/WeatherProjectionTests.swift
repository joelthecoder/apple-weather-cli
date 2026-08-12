import Foundation
import Testing

@testable import WeatherCore

@Suite("Compact weather projections")
struct WeatherProjectionTests {
    @Test("Summary and index use stable coordinate IDs")
    func stableLocationIDs() {
        let weather = place(latitude: 46.123, longitude: -80.568)
        let document = RichWeatherDocument(locations: [weather])

        #expect(document.schemaVersion == 4)
        #expect(document.summarized().locations[0].id == "46.123,-80.568")
        #expect(document.locationIndex().locations[0].id == "46.123,-80.568")
        #expect(document.source.attribution.serviceName == "Apple Weather")
        #expect(
            document.source.attribution.legalPageURL
                == "https://weatherkit.apple.com/legal-attribution.html"
        )
    }

    @Test("Detail projections include only requested collections")
    func boundedCollections() {
        let weather = place(latitude: 46.123, longitude: -80.568)
        let document = RichWeatherDocument(locations: [weather])
        let detail = document.detail(
            for: weather,
            hourlyCount: 3,
            dailyCount: 2,
            minuteCount: 5,
            includeAlerts: false
        )

        #expect(detail.hourly.isEmpty)
        #expect(detail.daily.isEmpty)
        #expect(detail.nextHour.isEmpty)
        #expect(detail.alerts.isEmpty)
    }

    @Test("Section projections omit everything not requested")
    func sectionProjection() throws {
        let weather = place(latitude: 46.123, longitude: -80.568)
        let document = RichWeatherDocument(locations: [weather])
        let selection = document.selection(
            for: weather,
            sections: [.location, .alerts, .hourly]
        )

        #expect(selection.location?.name == "Sunmere")
        #expect(selection.current == nil)
        #expect(selection.alerts?.isEmpty == true)
        #expect(selection.hourly?.isEmpty == true)
        #expect(selection.daily == nil)

        let data = try JSONEncoder().encode(selection)
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(object["id"] != nil)
        #expect(object["location"] != nil)
        #expect(object["alerts"] != nil)
        #expect(object["hourly"] != nil)
        #expect(object["current"] == nil)
        #expect(object["daily"] == nil)
    }

    @Test("Section names are stable CLI values")
    func sectionNames() {
        #expect(
            WeatherSection.allCases.map(\.rawValue) == [
                "location", "current", "today", "air-quality", "alerts", "alert-details",
                "hourly", "daily", "next-hour",
            ])
    }

    private func place(latitude: Double, longitude: Double) -> RichLocationWeather {
        RichLocationWeather(
            location: RichLocation(
                name: "Sunmere",
                secondaryName: nil,
                formattedAddress: nil,
                countryCode: "CA",
                timeZone: "America/Toronto",
                latitude: latitude,
                longitude: longitude,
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

private final class LocationResponseRunner: CommandRunning, @unchecked Sendable {
    private(set) var arguments: [String] = []

    func run(executable _: URL, arguments: [String]) throws -> CommandResult {
        self.arguments = arguments
        let outputIndex = try #require(arguments.firstIndex(of: "--output"))
        let output = URL(fileURLWithPath: arguments[outputIndex + 1])
        let json =
            """
            {"location":{"latitude":48.857,"longitude":2.352,"altitudeMeters":0,"horizontalAccuracyMeters":-1,"measuredAt":"2026-08-11T18:00:00Z","formattedAddress":"Paris, France","city":"Paris","country":"France","countryCode":"FR"}}
            """
        try Data(json.utf8).write(to: output)
        return CommandResult(status: 0, standardOutput: "", standardError: "")
    }
}

@Suite("Coordinate reverse geocoding")
struct CoordinateGeocodingTests {
    @Test("Migrates the former saved-location namespace without changing its timestamp")
    func savedLocationMigration() throws {
        let directory = FileManager.default.temporaryDirectory.appending(
            path: "weather-location-migration-\(UUID().uuidString)",
            directoryHint: .isDirectory
        )
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let oldCache = directory.appending(path: "old/location.json")
        let newCache = directory.appending(path: "new/location.json")
        try FileManager.default.createDirectory(
            at: oldCache.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let original =
            """
            {"cachedAt":"2026-08-12T12:00:00Z","location":{"latitude":46.123,"longitude":-80.568,"altitudeMeters":0,"horizontalAccuracyMeters":10,"measuredAt":"2026-08-12T12:00:00Z"}}
            """
        try Data(original.utf8).write(to: oldCache)

        let location = try PreciseLocationClient(
            runner: LocationResponseRunner(),
            cacheURL: newCache,
            legacyCacheURL: oldCache
        ).lastKnownLocation()

        #expect(location.latitude == 46.123)
        let migrated = try #require(
            JSONSerialization.jsonObject(with: Data(contentsOf: newCache)) as? [String: Any]
        )
        #expect(migrated["cachedAt"] as? String == "2026-08-12T12:00:00Z")
        let permissions =
            try FileManager.default.attributesOfItem(atPath: newCache.path)[
                .posixPermissions
            ] as? NSNumber
        #expect(permissions?.intValue == 0o600)
    }

    @Test("Current-place selection can skip reverse geocoding")
    func locationOnlyArguments() throws {
        let runner = LocationResponseRunner()
        _ = try PreciseLocationClient(runner: runner).locate(
            includeAddress: false,
            appURL: URL(fileURLWithPath: "/tmp/FakeLocation.app")
        )

        #expect(runner.arguments.contains("--no-geocode"))
    }

    @Test("Passes arbitrary coordinates to the helper app")
    func reverseGeocodeArguments() throws {
        let runner = LocationResponseRunner()
        let location = try PreciseLocationClient(runner: runner).reverseGeocode(
            latitude: 48.857,
            longitude: 2.352,
            appURL: URL(fileURLWithPath: "/tmp/FakeLocation.app")
        )

        #expect(location.city == "Paris")
        #expect(runner.arguments.suffix(4) == ["--latitude", "48.857", "--longitude", "2.352"])
    }

    @Test("Passes a city directly to native geocoding")
    func forwardGeocodeArguments() throws {
        let runner = LocationResponseRunner()
        let location = try PreciseLocationClient(runner: runner).geocode(
            "Paris, France",
            appURL: URL(fileURLWithPath: "/tmp/FakeLocation.app")
        )

        #expect(location.city == "Paris")
        #expect(runner.arguments.suffix(2) == ["--place", "Paris, France"])
    }
}
