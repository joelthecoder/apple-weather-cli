import Foundation

public struct WeatherSummaryDocument: Codable, Sendable {
    public let schemaVersion: Int
    public let generatedAt: Date
    public let source: RichWeatherSource
    public let locations: [WeatherLocationSummary]
}

public struct WeatherLocationIndexDocument: Codable, Sendable {
    public let schemaVersion: Int
    public let generatedAt: Date
    public let source: RichWeatherSource
    public let locations: [WeatherLocationIndexEntry]
}

public struct WeatherLocationIndexEntry: Codable, Sendable {
    public let id: String
    public let name: String?
    public let secondaryName: String?
    public let latitude: Double
    public let longitude: Double
    public let timeZone: String?
    public let isCurrentLocation: Bool?
    public let fetchedAt: Date?
    public let expiresAt: Date?
    public let hasCurrentConditions: Bool
    public let alertCount: Int
}

public struct WeatherLocationSummary: Codable, Sendable {
    public let id: String
    public let location: RichLocation
    public let fetchedAt: Date?
    public let expiresAt: Date?
    public let availability: RichWeatherAvailability?
    public let current: WeatherCurrentSummary?
    public let today: WeatherDaySummary?
    public let airQuality: WeatherAirQualitySummary?
    public let alerts: [WeatherAlertSummary]
}

public struct WeatherCurrentSummary: Codable, Sendable {
    public let asOf: Date
    public let condition: WeatherCode
    public let temperatureCelsius: Double
    public let feelsLikeCelsius: Double
    public let humidityPercent: Int
    public let uvIndex: Int
    public let windSpeedMetersPerSecond: Double
    public let windGustMetersPerSecond: Double
    public let precipitationIntensityMillimetersPerHour: Double
}

public struct WeatherDaySummary: Codable, Sendable {
    public let startsAt: Date
    public let condition: WeatherCode
    public let temperatureMinCelsius: Double
    public let temperatureMaxCelsius: Double
    public let precipitationChancePercent: Int
    public let precipitationAmountMillimeters: Double
    public let snowfallAmountMillimeters: Double
    public let sunrise: Date?
    public let sunset: Date?
}

public struct WeatherAirQualitySummary: Codable, Sendable {
    public let index: Int
    public let scale: String?
    public let scaleIdentifier: String?
    public let scaleName: String?
    public let scaleMinimumIndex: Int?
    public let scaleMaximumIndex: Int?
    public let categoryIndex: Int
    public let category: RichAirQualityCategory?
    public let primaryPollutant: CodedValue
    public let pollutants: [RichPollutant]
    public let providerName: String?
    public let learnMoreURL: String?
    public let measuredAt: Date?
    public let expiresAt: Date?
}

public struct WeatherAlertSummary: Codable, Sendable {
    public let id: String?
    public let description: String?
    public let source: String?
    public let severity: CodedValue
    public let significance: CodedValue
    public let effectiveAt: Date
    public let expiresAt: Date
    public let detailsURL: String?
}

public struct WeatherDetailDocument: Codable, Sendable {
    public let schemaVersion: Int
    public let generatedAt: Date
    public let source: RichWeatherSource
    public let location: WeatherLocationSummary
    public let hourly: [RichHourlyForecast]
    public let daily: [RichDailyForecast]
    public let nextHour: [RichMinuteForecast]
    public let alerts: [RichWeatherAlert]
}

public enum WeatherSection: String, CaseIterable, Codable, Sendable {
    case location
    case current
    case today
    case airQuality = "air-quality"
    case alerts
    case alertDetails = "alert-details"
    case hourly
    case daily
    case nextHour = "next-hour"
}

public struct WeatherSelectionDocument: Codable, Sendable {
    public let schemaVersion: Int
    public let generatedAt: Date
    public let source: RichWeatherSource
    public let id: String
    public let location: RichLocation?
    public let current: WeatherCurrentSummary?
    public let today: WeatherDaySummary?
    public let airQuality: WeatherAirQualitySummary?
    public let alerts: [WeatherAlertSummary]?
    public let alertDetails: [RichWeatherAlert]?
    public let hourly: [RichHourlyForecast]?
    public let daily: [RichDailyForecast]?
    public let nextHour: [RichMinuteForecast]?
}

extension RichWeatherDocument {
    public func summarized() -> WeatherSummaryDocument {
        WeatherSummaryDocument(
            schemaVersion: schemaVersion,
            generatedAt: generatedAt,
            source: source,
            locations: locations.map(\.summary)
        )
    }

    public func locationIndex() -> WeatherLocationIndexDocument {
        WeatherLocationIndexDocument(
            schemaVersion: schemaVersion,
            generatedAt: generatedAt,
            source: source,
            locations: locations.map { weather in
                WeatherLocationIndexEntry(
                    id: weather.locationID,
                    name: weather.location.name,
                    secondaryName: weather.location.secondaryName,
                    latitude: weather.location.latitude,
                    longitude: weather.location.longitude,
                    timeZone: weather.location.timeZone,
                    isCurrentLocation: weather.location.isCurrentLocation,
                    fetchedAt: weather.fetchedAt,
                    expiresAt: weather.expiresAt,
                    hasCurrentConditions: weather.current != nil,
                    alertCount: weather.alerts.count
                )
            }
        )
    }

    public func detail(
        for weather: RichLocationWeather,
        hourlyCount: Int = 0,
        dailyCount: Int = 0,
        minuteCount: Int = 0,
        includeAlerts: Bool = false
    ) -> WeatherDetailDocument {
        WeatherDetailDocument(
            schemaVersion: schemaVersion,
            generatedAt: generatedAt,
            source: source,
            location: weather.summary,
            hourly: Array(weather.hourly.prefix(max(0, hourlyCount))),
            daily: Array(weather.daily.prefix(max(0, dailyCount))),
            nextHour: Array((weather.nextHour?.minutes ?? []).prefix(max(0, minuteCount))),
            alerts: includeAlerts ? weather.alerts : []
        )
    }

    public func selection(
        for weather: RichLocationWeather,
        sections: Set<WeatherSection>,
        hourlyCount: Int = 6,
        dailyCount: Int = 3,
        minuteCount: Int = 12
    ) -> WeatherSelectionDocument {
        let summary = weather.summary
        return WeatherSelectionDocument(
            schemaVersion: schemaVersion,
            generatedAt: generatedAt,
            source: source,
            id: weather.locationID,
            location: sections.contains(.location) ? weather.location : nil,
            current: sections.contains(.current) ? summary.current : nil,
            today: sections.contains(.today) ? summary.today : nil,
            airQuality: sections.contains(.airQuality) ? summary.airQuality : nil,
            alerts: sections.contains(.alerts) ? summary.alerts : nil,
            alertDetails: sections.contains(.alertDetails) ? weather.alerts : nil,
            hourly: sections.contains(.hourly)
                ? Array(weather.hourly.prefix(max(0, hourlyCount))) : nil,
            daily: sections.contains(.daily)
                ? Array(weather.daily.prefix(max(0, dailyCount))) : nil,
            nextHour: sections.contains(.nextHour)
                ? Array((weather.nextHour?.minutes ?? []).prefix(max(0, minuteCount))) : nil
        )
    }
}

extension RichLocationWeather {
    public var locationID: String {
        String(
            format: "%.3f,%.3f",
            locale: Locale(identifier: "en_US_POSIX"),
            location.latitude,
            location.longitude
        )
    }

    public var summary: WeatherLocationSummary {
        WeatherLocationSummary(
            id: locationID,
            location: location,
            fetchedAt: fetchedAt,
            expiresAt: expiresAt,
            availability: availability,
            current: current.map {
                WeatherCurrentSummary(
                    asOf: $0.asOf,
                    condition: $0.condition,
                    temperatureCelsius: $0.temperatureCelsius,
                    feelsLikeCelsius: $0.feelsLikeCelsius,
                    humidityPercent: $0.humidityPercent,
                    uvIndex: $0.uvIndex,
                    windSpeedMetersPerSecond: $0.windSpeedMetersPerSecond,
                    windGustMetersPerSecond: $0.windGustMetersPerSecond,
                    precipitationIntensityMillimetersPerHour:
                        $0.precipitationIntensityMillimetersPerHour
                )
            },
            today: daily.first.map {
                WeatherDaySummary(
                    startsAt: $0.startsAt,
                    condition: $0.condition,
                    temperatureMinCelsius: $0.temperatureMinCelsius,
                    temperatureMaxCelsius: $0.temperatureMaxCelsius,
                    precipitationChancePercent: $0.precipitationChancePercent,
                    precipitationAmountMillimeters: $0.precipitationAmountMillimeters,
                    snowfallAmountMillimeters: $0.snowfallAmountMillimeters,
                    sunrise: $0.sunrise,
                    sunset: $0.sunset
                )
            },
            airQuality: airQuality.map {
                WeatherAirQualitySummary(
                    index: $0.index,
                    scale: $0.scale,
                    scaleIdentifier: $0.scaleDetails?.identifier,
                    scaleName: $0.scaleDetails?.name,
                    scaleMinimumIndex: $0.scaleDetails?.minimumIndex,
                    scaleMaximumIndex: $0.scaleDetails?.maximumIndex,
                    categoryIndex: $0.categoryIndex,
                    category: $0.category,
                    primaryPollutant: $0.primaryPollutant,
                    pollutants: $0.pollutants,
                    providerName: $0.providerName,
                    learnMoreURL: $0.learnMoreURL,
                    measuredAt: $0.measuredAt,
                    expiresAt: $0.expiresAt
                )
            },
            alerts: alerts.map {
                WeatherAlertSummary(
                    id: $0.id,
                    description: $0.description,
                    source: $0.source,
                    severity: $0.severity,
                    significance: $0.significance,
                    effectiveAt: $0.effectiveAt,
                    expiresAt: $0.expiresAt,
                    detailsURL: $0.detailsURL
                )
            }
        )
    }
}
