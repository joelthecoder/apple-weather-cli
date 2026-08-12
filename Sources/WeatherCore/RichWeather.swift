import Foundation

public struct RichWeatherDocument: Codable, Sendable {
    public let schemaVersion: Int
    public let generatedAt: Date
    public let source: RichWeatherSource
    public let locations: [RichLocationWeather]

    public init(
        generatedAt: Date = .now,
        refresh: RichWeatherRefresh? = nil,
        transport: String = "Weather.app local cache",
        isPrivateImplementation: Bool = true,
        attribution: RichWeatherAttribution = .appleWeather,
        locations: [RichLocationWeather]
    ) {
        schemaVersion = 4
        self.generatedAt = generatedAt
        source = RichWeatherSource(
            refresh: refresh,
            transport: transport,
            isPrivateImplementation: isPrivateImplementation,
            attribution: attribution
        )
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
    public let attribution: RichWeatherAttribution

    public init(
        refresh: RichWeatherRefresh? = nil,
        transport: String = "Weather.app local cache",
        isPrivateImplementation: Bool = true,
        attribution: RichWeatherAttribution = .appleWeather
    ) {
        name = "Apple Weather"
        self.transport = transport
        self.isPrivateImplementation = isPrivateImplementation
        self.refresh = refresh
        self.attribution = attribution
    }
}

public struct RichWeatherAttribution: Codable, Sendable {
    public let serviceName: String
    public let legalPageURL: String
    public let combinedMarkLightURL: String?
    public let combinedMarkDarkURL: String?
    public let squareMarkURL: String?

    public init(
        serviceName: String,
        legalPageURL: String,
        combinedMarkLightURL: String? = nil,
        combinedMarkDarkURL: String? = nil,
        squareMarkURL: String? = nil
    ) {
        self.serviceName = serviceName
        self.legalPageURL = legalPageURL
        self.combinedMarkLightURL = combinedMarkLightURL
        self.combinedMarkDarkURL = combinedMarkDarkURL
        self.squareMarkURL = squareMarkURL
    }

    public static let appleWeather = RichWeatherAttribution(
        serviceName: "Apple Weather",
        legalPageURL: "https://weatherkit.apple.com/legal-attribution.html"
    )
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
    public let datasetMetadata: RichDatasetMetadata
    public let availability: RichWeatherAvailability?
    public let current: RichCurrentConditions?
    public let airQuality: RichAirQuality?
    public let alertDetailsURL: String?
    public let alerts: [RichWeatherAlert]
    public let hourly: [RichHourlyForecast]
    public let daily: [RichDailyForecast]
    public let nextHour: RichNextHourForecast?
    public let news: [RichNewsPlacement]
    public let weatherChanges: RichWeatherChanges?
    public let historicalComparisons: [RichHistoricalComparison]
    public let dataNotice: RichDataNotice?

    public init(
        location: RichLocation,
        fetchedAt: Date?,
        expiresAt: Date?,
        datasetMetadata: RichDatasetMetadata = .init(),
        availability: RichWeatherAvailability? = nil,
        current: RichCurrentConditions?,
        airQuality: RichAirQuality?,
        alertDetailsURL: String? = nil,
        alerts: [RichWeatherAlert],
        hourly: [RichHourlyForecast],
        daily: [RichDailyForecast],
        nextHour: RichNextHourForecast?,
        news: [RichNewsPlacement] = [],
        weatherChanges: RichWeatherChanges? = nil,
        historicalComparisons: [RichHistoricalComparison] = [],
        dataNotice: RichDataNotice?
    ) {
        self.location = location
        self.fetchedAt = fetchedAt
        self.expiresAt = expiresAt
        self.datasetMetadata = datasetMetadata
        self.availability = availability
        self.current = current
        self.airQuality = airQuality
        self.alertDetailsURL = alertDetailsURL
        self.alerts = alerts
        self.hourly = hourly
        self.daily = daily
        self.nextHour = nextHour
        self.news = news
        self.weatherChanges = weatherChanges
        self.historicalComparisons = historicalComparisons
        self.dataNotice = dataNotice
    }
}

public enum RichAvailabilityStatus: String, Codable, Sendable {
    case available
    case temporarilyUnavailable
    case unsupported
    case unknown
}

public struct RichWeatherAvailability: Codable, Sendable {
    public let airQuality: RichAvailabilityStatus
    public let alerts: RichAvailabilityStatus
    public let nextHour: RichAvailabilityStatus

    public init(
        airQuality: RichAvailabilityStatus,
        alerts: RichAvailabilityStatus,
        nextHour: RichAvailabilityStatus
    ) {
        self.airQuality = airQuality
        self.alerts = alerts
        self.nextHour = nextHour
    }
}

public struct RichDatasetMetadata: Codable, Sendable {
    public let airQuality: RichWeatherMetadata?
    public let currentWeather: RichWeatherMetadata?
    public let forecastDaily: RichWeatherMetadata?
    public let forecastHourly: RichWeatherMetadata?
    public let forecastNextHour: RichWeatherMetadata?
    public let news: RichWeatherMetadata?
    public let weatherAlerts: RichWeatherMetadata?
    public let weatherChanges: RichWeatherMetadata?
    public let historicalComparisons: RichWeatherMetadata?
    public let locationInfo: RichWeatherMetadata?

    public init(
        airQuality: RichWeatherMetadata? = nil,
        currentWeather: RichWeatherMetadata? = nil,
        forecastDaily: RichWeatherMetadata? = nil,
        forecastHourly: RichWeatherMetadata? = nil,
        forecastNextHour: RichWeatherMetadata? = nil,
        news: RichWeatherMetadata? = nil,
        weatherAlerts: RichWeatherMetadata? = nil,
        weatherChanges: RichWeatherMetadata? = nil,
        historicalComparisons: RichWeatherMetadata? = nil,
        locationInfo: RichWeatherMetadata? = nil
    ) {
        self.airQuality = airQuality
        self.currentWeather = currentWeather
        self.forecastDaily = forecastDaily
        self.forecastHourly = forecastHourly
        self.forecastNextHour = forecastNextHour
        self.news = news
        self.weatherAlerts = weatherAlerts
        self.weatherChanges = weatherChanges
        self.historicalComparisons = historicalComparisons
        self.locationInfo = locationInfo
    }
}

public struct RichWeatherMetadata: Codable, Sendable {
    public let attributionURL: String?
    public let expiresAt: Date
    public let language: String?
    public let latitude: Double
    public let longitude: Double
    public let providerLogo: String?
    public let providerName: String?
    public let readAt: Date
    public let reportedAt: Date?
    public let temporarilyUnavailable: Bool
    public let sourceType: CodedValue
}

public struct RichLocation: Codable, Sendable {
    public let name: String?
    public let secondaryName: String?
    public let formattedAddress: String?
    public let street: String?
    public let city: String?
    public let region: String?
    public let postalCode: String?
    public let country: String?
    public let countryCode: String?
    public let timeZone: String?
    public let latitude: Double
    public let longitude: Double
    public let isCurrentLocation: Bool?

    public init(
        name: String?,
        secondaryName: String?,
        formattedAddress: String?,
        street: String? = nil,
        city: String? = nil,
        region: String? = nil,
        postalCode: String? = nil,
        country: String? = nil,
        countryCode: String?,
        timeZone: String?,
        latitude: Double,
        longitude: Double,
        isCurrentLocation: Bool?
    ) {
        self.name = name
        self.secondaryName = secondaryName
        self.formattedAddress = formattedAddress
        self.street = street
        self.city = city
        self.region = region
        self.postalCode = postalCode
        self.country = country
        self.countryCode = countryCode
        self.timeZone = timeZone
        self.latitude = latitude
        self.longitude = longitude
        self.isCurrentLocation = isCurrentLocation
    }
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
    public let perceivedPrecipitationIntensityMillimetersPerHour: Double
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
    public let precipitationByTypePastHour: [RichPrecipitationRange]
    public let precipitationByTypePast6Hours: [RichPrecipitationRange]
    public let precipitationByTypePast24Hours: [RichPrecipitationRange]
    public let precipitationByTypeNextHour: [RichPrecipitationRange]
    public let precipitationByTypeNext6Hours: [RichPrecipitationRange]
    public let precipitationByTypeNext24Hours: [RichPrecipitationRange]
}

public struct RichPrecipitationRange: Codable, Sendable {
    public let precipitationType: CodedValue
    public let expectedMillimeters: Double
    public let expectedSnowMillimeters: Double
    public let minimumSnowMillimeters: Double
    public let maximumSnowMillimeters: Double
}

public struct RichAirQuality: Codable, Sendable {
    public let index: Int
    public let scale: String?
    public let categoryIndex: Int
    public let isSignificant: Bool
    public let primaryPollutant: CodedValue
    public let previousDayComparison: CodedValue
    public let pollutants: [RichPollutant]
    public let scaleDetails: RichAirQualityScale?
    public let category: RichAirQualityCategory?
    public let providerName: String?
    public let learnMoreURL: String?
    public let measuredAt: Date?
    public let expiresAt: Date?

    public init(
        index: Int,
        scale: String?,
        categoryIndex: Int,
        isSignificant: Bool,
        primaryPollutant: CodedValue,
        previousDayComparison: CodedValue,
        pollutants: [RichPollutant],
        scaleDetails: RichAirQualityScale? = nil,
        category: RichAirQualityCategory? = nil,
        providerName: String? = nil,
        learnMoreURL: String? = nil,
        measuredAt: Date? = nil,
        expiresAt: Date? = nil
    ) {
        self.index = index
        self.scale = scale
        self.categoryIndex = categoryIndex
        self.isSignificant = isSignificant
        self.primaryPollutant = primaryPollutant
        self.previousDayComparison = previousDayComparison
        self.pollutants = pollutants
        self.scaleDetails = scaleDetails
        self.category = category
        self.providerName = providerName
        self.learnMoreURL = learnMoreURL
        self.measuredAt = measuredAt
        self.expiresAt = expiresAt
    }
}

public struct RichAirQualityScale: Codable, Sendable {
    public let identifier: String?
    public let name: String?
    public let shortName: String?
    public let minimumIndex: Int?
    public let maximumIndex: Int?
    public let isNumerical: Bool?
    public let categories: [RichAirQualityCategory]

    public init(
        identifier: String?,
        name: String?,
        shortName: String?,
        minimumIndex: Int?,
        maximumIndex: Int?,
        isNumerical: Bool?,
        categories: [RichAirQualityCategory]
    ) {
        self.identifier = identifier
        self.name = name
        self.shortName = shortName
        self.minimumIndex = minimumIndex
        self.maximumIndex = maximumIndex
        self.isNumerical = isNumerical
        self.categories = categories
    }
}

public struct RichAirQualityCategory: Codable, Sendable {
    public let index: Int
    public let name: String
    public let minimumIndex: Int
    public let maximumIndex: Int
    public let recommendation: String?
    public let color: String?
    public let symbolName: String?

    public init(
        index: Int,
        name: String,
        minimumIndex: Int,
        maximumIndex: Int,
        recommendation: String?,
        color: String?,
        symbolName: String?
    ) {
        self.index = index
        self.name = name
        self.minimumIndex = minimumIndex
        self.maximumIndex = maximumIndex
        self.recommendation = recommendation
        self.color = color
        self.symbolName = symbolName
    }
}

public struct RichPollutant: Codable, Sendable {
    public let pollutant: CodedValue
    public let amount: Double
    public let unit: CodedValue
}

public struct RichWeatherAlert: Codable, Sendable {
    public let id: String?
    public let areaID: String?
    public let areaName: String?
    public let attributionURL: String?
    public let description: String?
    public let eventToken: String?
    public let phenomenon: String?
    public let source: String?
    public let eventSource: String?
    public let countryCode: String?
    public let detailsURL: String?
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
    public let responses: [CodedValue]
    public let area: String?
    public let eventTexts: [RichLocalizedMessage]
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
    public let cloudCoverLowAltitudePercent: Int
    public let cloudCoverMidAltitudePercent: Int
    public let cloudCoverHighAltitudePercent: Int
    public let uvIndex: Int
    public let visibilityMeters: Double
    public let pressureMillibars: Double
    public let pressureTrend: CodedValue
    public let windDirectionDegrees: Int
    public let windSpeedMetersPerSecond: Double
    public let windGustMetersPerSecond: Double
    public let precipitationChancePercent: Int
    public let precipitationType: CodedValue
    public let precipitationAmountMillimeters: Double
    public let precipitationIntensityMillimetersPerHour: Double
    public let perceivedPrecipitationIntensityMillimetersPerHour: Double
    public let snowfallAmountMillimeters: Double
    public let snowfallIntensityMillimetersPerHour: Double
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
    public let precipitationByType: [RichPrecipitationRange]
    public let snowfallAmountMillimeters: Double
    public let uvIndexMax: Int
    public let windSpeedAverageMetersPerSecond: Double
    public let windSpeedMaxMetersPerSecond: Double
    public let windGustMaxMetersPerSecond: Double
    public let visibilityMinMeters: Double
    public let visibilityMaxMeters: Double
    public let sunrise: Date?
    public let sunriseCivil: Date?
    public let sunriseNautical: Date?
    public let sunriseAstronomical: Date?
    public let sunset: Date?
    public let sunsetCivil: Date?
    public let sunsetNautical: Date?
    public let sunsetAstronomical: Date?
    public let solarMidnight: Date?
    public let solarNoon: Date?
    public let moonrise: Date?
    public let moonset: Date?
    public let moonPhase: CodedValue
    public let temperatureMaxAt: Date?
    public let temperatureMinAt: Date?
    public let daytime: RichDayPartForecast?
    public let overnight: RichDayPartForecast?
    public let restOfDay: RichDayPartForecast?
}

public struct RichDayPartForecast: Codable, Sendable {
    public let startsAt: Date
    public let endsAt: Date
    public let condition: WeatherCode
    public let daylight: Bool
    public let cloudCoverPercent: Int
    public let cloudCoverLowAltitudePercent: Int
    public let cloudCoverMidAltitudePercent: Int
    public let cloudCoverHighAltitudePercent: Int
    public let humidityPercent: Int
    public let humidityMinPercent: Int
    public let humidityMaxPercent: Int
    public let precipitationAmountMillimeters: Double
    public let precipitationByType: [RichPrecipitationRange]
    public let precipitationChancePercent: Int
    public let precipitationType: CodedValue
    public let snowfallAmountMillimeters: Double
    public let temperatureMinCelsius: Double
    public let temperatureMaxCelsius: Double
    public let temperatureApparentMinCelsius: Double
    public let temperatureApparentMaxCelsius: Double
    public let visibilityMinMeters: Double
    public let visibilityMaxMeters: Double
    public let windDirectionDegrees: Int
    public let windSpeedMetersPerSecond: Double
    public let windSpeedMaxMetersPerSecond: Double
    public let windGustMaxMetersPerSecond: Double
    public let uvIndexMin: Int
    public let uvIndexMax: Int
    public let precipitationIntensityMaxMillimetersPerHour: Double
    public let perceivedPrecipitationIntensityMaxMillimetersPerHour: Double
}

public struct RichNextHourForecast: Codable, Sendable {
    public let startsAt: Date?
    public let endsAt: Date?
    public let conditions: [RichForecastCondition]
    public let summaries: [RichForecastPeriodSummary]
    public let minutes: [RichMinuteForecast]
}

public struct RichForecastCondition: Codable, Sendable {
    public let startsAt: Date
    public let endsAt: Date?
    public let forecastToken: CodedValue
    public let parameters: [RichPrecipitationConditionParameter]
    public let beginCondition: CodedValue
    public let endCondition: CodedValue
}

public struct RichPrecipitationConditionParameter: Codable, Sendable {
    public let type: CodedValue
    public let date: Date
}

public struct RichForecastPeriodSummary: Codable, Sendable {
    public let startsAt: Date
    public let endsAt: Date?
    public let condition: CodedValue
    public let precipitationChancePercent: Int
    public let precipitationIntensityMillimetersPerHour: Double
}

public struct RichMinuteForecast: Codable, Sendable {
    public let startsAt: Date
    public let precipitationChancePercent: Int
    public let precipitationIntensityMillimetersPerHour: Double
    public let perceivedPrecipitationIntensityMillimetersPerHour: Double
}

public struct RichNewsPlacement: Codable, Sendable {
    public let priority: Int
    public let placement: CodedValue
    public let articles: [RichNewsArticle]
}

public struct RichNewsArticle: Codable, Sendable {
    public let id: String?
    public let locale: String?
    public let headlineOverride: String?
    public let supportedStorefronts: [String]
    public let phenomena: [String]
    public let alertIDs: [String]
    public let callToAction: RichCallToAction?
}

public struct RichCallToAction: Codable, Sendable {
    public let label: String?
    public let url: String?
}

public struct RichWeatherChanges: Codable, Sendable {
    public let forecastStartsAt: Date
    public let forecastEndsAt: Date
    public let changes: [RichTrendDeviation]
}

public struct RichTrendDeviation: Codable, Sendable {
    public let forecastStartsAt: Date
    public let forecastEndsAt: Date
    public let maxTemperatureChange: CodedValue
    public let minTemperatureChange: CodedValue
    public let daytimePrecipitationChange: CodedValue
    public let nighttimePrecipitationChange: CodedValue
}

public struct RichHistoricalComparison: Codable, Sendable {
    public let condition: CodedValue
    public let currentValue: Double
    public let baselineValue: Double
    public let deviation: CodedValue
    public let baselineType: CodedValue
    public let baselineStartsAt: Date?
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
    public func includingPreciseLocation(
        _ precise: PreciseLocation,
        includeAddress: Bool = true
    ) -> RichWeatherDocument {
        guard
            let match = locations.indices.min(by: {
                locations[$0].location.distanceSquared(to: precise)
                    < locations[$1].location.distanceSquared(to: precise)
            })
        else { return self }

        let updated = locations.enumerated().map { index, weather in
            let location = weather.location
            let isMatch = index == match
            let updatedLocation = RichLocation(
                name: location.name,
                secondaryName: location.secondaryName,
                formattedAddress: isMatch
                    ? (includeAddress ? precise.formattedAddress : nil)
                    : location.formattedAddress,
                street: isMatch ? (includeAddress ? precise.street : nil) : location.street,
                city: isMatch ? (includeAddress ? precise.city : nil) : location.city,
                region: isMatch ? (includeAddress ? precise.region : nil) : location.region,
                postalCode: isMatch
                    ? (includeAddress ? precise.postalCode : nil)
                    : location.postalCode,
                country: isMatch ? (includeAddress ? precise.country : nil) : location.country,
                countryCode: isMatch && includeAddress
                    ? (precise.countryCode ?? location.countryCode)
                    : location.countryCode,
                timeZone: location.timeZone,
                latitude: isMatch ? precise.latitude : location.latitude,
                longitude: isMatch ? precise.longitude : location.longitude,
                isCurrentLocation: isMatch
            )
            return RichLocationWeather(
                location: updatedLocation,
                fetchedAt: weather.fetchedAt,
                expiresAt: weather.expiresAt,
                datasetMetadata: weather.datasetMetadata,
                availability: weather.availability,
                current: weather.current,
                airQuality: weather.airQuality,
                alertDetailsURL: weather.alertDetailsURL,
                alerts: weather.alerts,
                hourly: weather.hourly,
                daily: weather.daily,
                nextHour: weather.nextHour,
                news: weather.news,
                weatherChanges: weather.weatherChanges,
                historicalComparisons: weather.historicalComparisons,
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
