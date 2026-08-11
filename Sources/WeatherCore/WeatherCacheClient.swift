import Foundation

public struct WeatherCacheClient<Runner: CommandRunning>: Sendable {
    public enum CacheError: Error, LocalizedError {
        case unavailable(String)
        case noWeatherData

        public var errorDescription: String? {
            switch self {
            case .unavailable(let detail):
                "Could not read Weather.app's local cache: \(detail)"
            case .noWeatherData:
                "Weather.app has not cached any weather yet. Run with --refresh once."
            }
        }
    }

    private let runner: Runner
    private let dataDirectoryURL: URL
    private let store: WeatherCacheStore

    public init(
        runner: Runner,
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
    ) {
        self.runner = runner
        let cache = homeDirectory.appending(
            path: "Library/Containers/com.apple.weather/Data/Library/Caches/com.apple.weather",
            directoryHint: .isDirectory
        )
        dataDirectoryURL = cache.appending(path: "fsCachedData", directoryHint: .isDirectory)
        store = WeatherCacheStore(databaseURL: cache.appending(path: "Cache.db"))
    }

    public func loadAll(refresh: RichWeatherRefresh? = nil) throws -> RichWeatherDocument {
        let latest = try store.rows(queryNamed: "latest-weather")
        guard !latest.isEmpty else { throw CacheError.noWeatherData }

        let names = try locationNames()
        var seen: [NamedCoordinate] = []
        let decoder = WeatherCacheDecoder()
        let locations = try latest.compactMap { row -> RichLocationWeather? in
            guard let request = CachedRequest(url: row.requestKey) else { return nil }
            let coordinate = NamedCoordinate(
                latitude: request.latitude,
                longitude: request.longitude,
                name: "",
                secondaryName: nil,
                countryCode: nil
            )
            guard
                !seen.contains(where: {
                    $0.distanceSquared(
                        latitude: request.latitude,
                        longitude: request.longitude
                    ) < 0.000_004
                })
            else { return nil }
            seen.append(coordinate)
            let data = try Data(contentsOf: dataDirectoryURL.appending(path: row.filename))
            let fallback = nearestName(
                latitude: request.latitude, longitude: request.longitude, in: names)
            return try decoder.decode(
                data,
                latitude: request.latitude,
                longitude: request.longitude,
                timeZone: request.timeZone,
                fallbackName: fallback
            )
        }
        guard !locations.isEmpty else { throw CacheError.noWeatherData }
        return RichWeatherDocument(refresh: refresh, locations: locations)
    }

    public func refreshAndWait(
        timeout: TimeInterval = 12,
        pollInterval: TimeInterval = 0.25
    ) throws -> RichWeatherRefresh {
        let requestedAt = Date.now
        let previousTimestamp = try? latestTimestamp()
        let wasFresh = (try? loadAll().isFresh(at: requestedAt)) == true

        let result = try runner.run(
            executable: URL(fileURLWithPath: "/usr/bin/open"),
            arguments: ["-gj", "weather://"]
        )
        guard result.status == 0 else {
            throw CacheError.unavailable(
                result.standardError.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }

        if wasFresh {
            return RichWeatherRefresh(requestedAt: requestedAt, outcome: .cacheAlreadyFresh)
        }

        let deadline = requestedAt.addingTimeInterval(timeout)
        repeat {
            if let timestamp = try? latestTimestamp(), timestamp != previousTimestamp {
                return RichWeatherRefresh(requestedAt: requestedAt, outcome: .updated)
            }
            if (try? loadAll().isFresh(at: Date.now)) == true {
                return RichWeatherRefresh(requestedAt: requestedAt, outcome: .updated)
            }
            Thread.sleep(forTimeInterval: pollInterval)
        } while Date.now < deadline

        return RichWeatherRefresh(requestedAt: requestedAt, outcome: .timedOut)
    }

    private func latestTimestamp() throws -> String? {
        try store.rows(queryNamed: "latest-weather").first?.timestamp
    }

    private func locationNames() throws -> [NamedCoordinate] {
        let candidates = try store.rows(queryNamed: "location-info")
        var seen: [NamedCoordinate] = []
        return candidates.compactMap { row in
            guard let request = CachedRequest(url: row.requestKey) else { return nil }
            guard
                !seen.contains(where: {
                    $0.distanceSquared(
                        latitude: request.latitude,
                        longitude: request.longitude
                    ) < 0.000_004
                })
            else { return nil }
            guard
                let data = try? Data(
                    contentsOf: dataDirectoryURL.appending(path: row.filename)),
                let decoded = try? WeatherCacheDecoder().decode(
                    data,
                    latitude: request.latitude,
                    longitude: request.longitude,
                    timeZone: request.timeZone
                ),
                let name = decoded.location.name
            else { return nil }
            let coordinate = NamedCoordinate(
                latitude: request.latitude,
                longitude: request.longitude,
                name: name,
                secondaryName: decoded.location.secondaryName,
                countryCode: decoded.location.countryCode
            )
            seen.append(coordinate)
            return coordinate
        }
    }

    private func nearestName(
        latitude: Double, longitude: Double, in names: [NamedCoordinate]
    ) -> String? {
        names.min { left, right in
            left.distanceSquared(latitude: latitude, longitude: longitude)
                < right.distanceSquared(latitude: latitude, longitude: longitude)
        }.flatMap { match in
            match.distanceSquared(latitude: latitude, longitude: longitude) < 0.01
                ? match.name : nil
        }
    }

    private struct CachedRequest {
        let latitude: Double
        let longitude: Double
        let timeZone: String?

        init?(url: String) {
            guard let components = URLComponents(string: url) else { return nil }
            let parts = components.path.split(separator: "/")
            guard
                parts.count >= 4,
                let latitude = Double(parts[parts.count - 2]),
                let longitude = Double(parts[parts.count - 1])
            else { return nil }
            self.latitude = latitude
            self.longitude = longitude
            timeZone = components.queryItems?.first(where: { $0.name == "timezone" })?.value
        }

    }

    private struct NamedCoordinate {
        let latitude: Double
        let longitude: Double
        let name: String
        let secondaryName: String?
        let countryCode: String?

        func distanceSquared(latitude: Double, longitude: Double) -> Double {
            let latitudeDelta = self.latitude - latitude
            let longitudeDelta = self.longitude - longitude
            return (latitudeDelta * latitudeDelta) + (longitudeDelta * longitudeDelta)
        }
    }
}

extension RichWeatherDocument {
    fileprivate func isFresh(at date: Date) -> Bool {
        !locations.isEmpty
            && locations.allSatisfy { location in
                guard let expiresAt = location.expiresAt else { return false }
                return expiresAt > date
            }
    }
}
