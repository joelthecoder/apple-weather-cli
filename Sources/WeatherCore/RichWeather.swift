import Foundation

public struct RichWeatherDocument: Codable, Sendable {
    public let schemaVersion: Int
    public let generatedAt: Date
    public let source: RichWeatherSource
    public let locations: [RichLocationWeather]

    public init(
        generatedAt: Date = .now,
        refresh: RichWeatherRefresh? = nil,
        locations: [RichLocationWeather]
    ) {
        schemaVersion = 3
        self.generatedAt = generatedAt
        source = RichWeatherSource(refresh: refresh)
        self.locations = locations
    }

    private init(
        schemaVersion: Int,
        generatedAt: Date,
        source: RichWeatherSource,
        locations: [RichLocationWeather]
    ) {
        self.schemaVersion = schemaVersion
        self.generatedAt = generatedAt
        self.source = source
        self.locations = locations
    }
}

public struct RichWeatherSource: Codable, Sendable {
    public let name: String
    public let transport: String
    public let isPrivateImplementation: Bool
    public let refresh: RichWeatherRefresh?

    public init(refresh: RichWeatherRefresh? = nil) {
        name = "Apple Weather"
        transport = "Weather.app local cache"
        isPrivateImplementation = true
        self.refresh = refresh
    }
}

public struct RichWeatherRefresh: Codable, Sendable {
    public enum Outcome: String, Codable, Sendable {
        case cacheAlreadyFresh
        case updated
        case timedOut
        case skipped
    }

    public let requestedAt: Date
    public let completedAt: Date
    public let outcome: Outcome

    public init(requestedAt: Date, completedAt: Date = .now, outcome: Outcome) {
        self.requestedAt = requestedAt
        self.completedAt = completedAt
        self.outcome = outcome
    }
}

public struct RichLocationWeather: Codable, Sendable {
    public let location: RichLocation
    public let fetchedAt: Date?
    public let expiresAt: Date?
    public let current: RichCurrentConditions?
    public let airQuality: RichAirQuality?
    public let alerts: [RichWeatherAlert]
    public let hourly: [RichHourlyForecast]
    public let daily: [RichDailyForecast]
    public let nextHour: [RichMinuteForecast]
    public let dataNotice: RichDataNotice?
}

public struct RichLocation: Codable, Sendable {
    public let name: String?
    public let secondaryName: String?
    public let formattedAddress: String?
    public let countryCode: String?
    public let timeZone: String?
    public let latitude: Double
    public let longitude: Double
    public let isCurrentLocation: Bool?
}

public struct RichCurrentConditions: Codable, Sendable {
    public let asOf: Date
    public let condition: WeatherCode
    public let daylight: Bool
    public let temperatureCelsius: Double
    public let feelsLikeCelsius: Double
    public let dewPointCelsius: Double
    public let humidityPercent: Int
    public let cloudCoverPercent: Int
    public let cloudCoverLowAltitudePercent: Int
    public let cloudCoverMidAltitudePercent: Int
    public let cloudCoverHighAltitudePercent: Int
    public let uvIndex: Int
    public let pressureMillibars: Double
    public let pressureTrend: CodedValue
    public let visibilityMeters: Double
    public let windDirectionDegrees: Int
    public let windSpeedMetersPerSecond: Double
    public let windGustMetersPerSecond: Double
    public let precipitationIntensityMillimetersPerHour: Double
    public let precipitationAmountPastHourMillimeters: Double
    public let precipitationAmountPast6HoursMillimeters: Double
    public let precipitationAmountPast24HoursMillimeters: Double
    public let precipitationAmountNextHourMillimeters: Double
    public let precipitationAmountNext6HoursMillimeters: Double
    public let precipitationAmountNext24HoursMillimeters: Double
    public let snowfallAmountPastHourMillimeters: Double
    public let snowfallAmountPast6HoursMillimeters: Double
    public let snowfallAmountPast24HoursMillimeters: Double
    public let snowfallAmountNextHourMillimeters: Double
    public let snowfallAmountNext6HoursMillimeters: Double
    public let snowfallAmountNext24HoursMillimeters: Double
}

public struct RichAirQuality: Codable, Sendable {
    public let index: Int
    public let scale: String?
    public let categoryIndex: Int
    public let isSignificant: Bool
    public let primaryPollutant: CodedValue
    public let previousDayComparison: CodedValue
    public let pollutants: [RichPollutant]
}

public struct RichPollutant: Codable, Sendable {
    public let pollutant: CodedValue
    public let amount: Double
    public let unit: CodedValue
}

public struct RichWeatherAlert: Codable, Sendable {
    public let id: String?
    public let areaName: String?
    public let area: String?
    public let description: String?
    public let phenomenon: String?
    public let source: String?
    public let eventSource: String?
    public let countryCode: String?
    public let detailsURL: String?
    public let attributionURL: String?
    public let effectiveAt: Date
    public let expiresAt: Date
    public let issuedAt: Date
    public let eventStartsAt: Date?
    public let eventEndsAt: Date?
    public let severity: CodedValue
    public let significance: CodedValue
    public let urgency: CodedValue
    public let certainty: CodedValue
    public let importance: CodedValue
    public let messages: [RichLocalizedMessage]
}

public struct RichLocalizedMessage: Codable, Sendable {
    public let language: String?
    public let message: String?
}

public struct RichHourlyForecast: Codable, Sendable {
    public let startsAt: Date
    public let condition: WeatherCode
    public let daylight: Bool
    public let temperatureCelsius: Double
    public let feelsLikeCelsius: Double
    public let dewPointCelsius: Double
    public let humidityPercent: Int
    public let cloudCoverPercent: Int
    public let uvIndex: Int
    public let visibilityMeters: Double
    public let pressureMillibars: Double
    public let windDirectionDegrees: Int
    public let windSpeedMetersPerSecond: Double
    public let windGustMetersPerSecond: Double
    public let precipitationChancePercent: Int
    public let precipitationType: CodedValue
    public let precipitationAmountMillimeters: Double
    public let precipitationIntensityMillimetersPerHour: Double
    public let snowfallAmountMillimeters: Double
}

public struct RichDailyForecast: Codable, Sendable {
    public let startsAt: Date
    public let endsAt: Date
    public let condition: WeatherCode
    public let temperatureMinCelsius: Double
    public let temperatureMaxCelsius: Double
    public let humidityMinPercent: Int
    public let humidityMaxPercent: Int
    public let precipitationChancePercent: Int
    public let precipitationType: CodedValue
    public let precipitationAmountMillimeters: Double
    public let snowfallAmountMillimeters: Double
    public let uvIndexMax: Int
    public let windSpeedAverageMetersPerSecond: Double
    public let windSpeedMaxMetersPerSecond: Double
    public let windGustMaxMetersPerSecond: Double
    public let visibilityMinMeters: Double
    public let visibilityMaxMeters: Double
    public let sunrise: Date?
    public let sunset: Date?
    public let moonrise: Date?
    public let moonset: Date?
    public let moonPhase: CodedValue
}

public struct RichMinuteForecast: Codable, Sendable {
    public let startsAt: Date
    public let precipitationChancePercent: Int
    public let precipitationIntensityMillimetersPerHour: Double
}

public struct RichDataNotice: Codable, Sendable {
    public let id: String?
    public let title: String?
    public let subtitle: String?
    public let symbolName: String?
    public let learnMoreURL: String?
}

public struct WeatherCode: Codable, Sendable {
    public let code: Int
    public let name: String
    public let artwork: WeatherArtwork
}

public struct WeatherArtwork: Codable, Sendable {
    public let kind: String
    public let name: String
    public let renderingMode: String
    public let emoji: String
}

public struct CodedValue: Codable, Sendable {
    public let code: Int
    public let name: String
}

extension RichWeatherDocument {
    public func includingPreciseLocation(_ precise: PreciseLocation) -> RichWeatherDocument {
        guard
            let match = locations.indices.min(by: {
                locations[$0].location.distanceSquared(to: precise)
                    < locations[$1].location.distanceSquared(to: precise)
            })
        else { return self }

        let updated = locations.enumerated().map { index, weather in
            let location = weather.location
            let updatedLocation = RichLocation(
                name: location.name,
                secondaryName: location.secondaryName,
                formattedAddress: index == match ? precise.formattedAddress : nil,
                countryCode: location.countryCode,
                timeZone: location.timeZone,
                latitude: location.latitude,
                longitude: location.longitude,
                isCurrentLocation: index == match
            )
            return RichLocationWeather(
                location: updatedLocation,
                fetchedAt: weather.fetchedAt,
                expiresAt: weather.expiresAt,
                current: weather.current,
                airQuality: weather.airQuality,
                alerts: weather.alerts,
                hourly: weather.hourly,
                daily: weather.daily,
                nextHour: weather.nextHour,
                dataNotice: weather.dataNotice
            )
        }
        return RichWeatherDocument(
            schemaVersion: schemaVersion,
            generatedAt: generatedAt,
            source: source,
            locations: updated
        )
    }
}

extension RichLocation {
    fileprivate func distanceSquared(to precise: PreciseLocation) -> Double {
        let latitudeDelta = latitude - precise.latitude
        let longitudeDelta = longitude - precise.longitude
        return (latitudeDelta * latitudeDelta) + (longitudeDelta * longitudeDelta)
    }
}
