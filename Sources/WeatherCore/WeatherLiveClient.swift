import Foundation

public struct WeatherLiveResult: Sendable {
    public let attribution: RichWeatherAttribution
    public let locations: [RichLocationWeather]
}

enum WeatherKitPollutantNormalizer {
    static func primaryName(_ name: String?) -> String {
        name ?? "notAvailable"
    }

    static func normalize(amount: Double, displayUnit: String) -> (Double, CodedValue) {
        switch displayUnit {
        case "ppb":
            (amount / 1_000, CodedValue(code: 0, name: "partsPerBillion"))
        case "microgramsPerM3":
            (amount * 1_000, CodedValue(code: 1, name: "microgramsPerCubicMeter"))
        default:
            (amount, CodedValue(code: -1, name: displayUnit))
        }
    }
}

public struct WeatherLiveClient<Runner: CommandRunning>: Sendable {
    public enum LiveError: Error, LocalizedError {
        case helperMissing
        case requestFailed(String)
        case incompleteResponse

        public var errorDescription: String? {
            switch self {
            case .helperMissing:
                "The bundled live-weather helper is missing. Reinstall apple-weather."
            case .requestFailed(let detail):
                "Apple Weather live request failed: \(detail)"
            case .incompleteResponse:
                "Apple Weather returned an incomplete live response."
            }
        }
    }

    private let runner: Runner

    public init(runner: Runner) {
        self.runner = runner
    }

    public func fetch(location: RichLocation) throws -> RichLocationWeather {
        guard let result = try fetchResult(location: location).locations.first else {
            throw LiveError.incompleteResponse
        }
        return result
    }

    public func fetchResult(location: RichLocation) throws -> WeatherLiveResult {
        let seed = RichLocationWeather(
            location: location,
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
        let result = try refreshResult([seed])
        guard result.locations.count == 1 else {
            throw LiveError.incompleteResponse
        }
        return result
    }

    public func refresh(
        _ cached: [RichLocationWeather],
        at coordinates: [(latitude: Double, longitude: Double)]? = nil
    ) throws -> [RichLocationWeather] {
        try refreshResult(cached, at: coordinates).locations
    }

    public func refreshResult(
        _ cached: [RichLocationWeather],
        at coordinates: [(latitude: Double, longitude: Double)]? = nil
    ) throws -> WeatherLiveResult {
        guard !cached.isEmpty else {
            return WeatherLiveResult(attribution: .appleWeather, locations: [])
        }
        guard
            let helper = Bundle.module.url(
                forResource: "live-weather", withExtension: "swift", subdirectory: "Resources")
        else { throw LiveError.helperMissing }

        let requestCoordinates =
            coordinates
            ?? cached.map {
                (latitude: $0.location.latitude, longitude: $0.location.longitude)
            }
        guard requestCoordinates.count == cached.count else { throw LiveError.incompleteResponse }
        let arguments = requestCoordinates.flatMap {
            [String($0.latitude), String($0.longitude)]
        }
        let result = try runner.run(
            executable: URL(fileURLWithPath: "/usr/bin/xcrun"),
            arguments: ["swift", helper.path] + arguments
        )
        guard result.status == 0 else {
            let detail = result.standardError.trimmingCharacters(in: .whitespacesAndNewlines)
            throw LiveError.requestFailed(
                detail.isEmpty ? "the helper exited unsuccessfully" : detail)
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let response = try decoder.decode(
            WKResponse.self, from: Data(result.standardOutput.utf8))
        guard response.locations.count == cached.count else { throw LiveError.incompleteResponse }
        return WeatherLiveResult(
            attribution: response.attribution,
            locations: zip(response.locations, cached).map { live($0, fallback: $1) }
        )
    }

    private func live(_ envelope: WKEnvelope, fallback: RichLocationWeather) -> RichLocationWeather
    {
        let weather = envelope.weather
        let currentMetadata = weather.currentWeather.metadata
        return RichLocationWeather(
            location: RichLocation(
                name: fallback.location.name,
                secondaryName: fallback.location.secondaryName,
                formattedAddress: fallback.location.formattedAddress,
                street: fallback.location.street,
                city: fallback.location.city,
                region: fallback.location.region,
                postalCode: fallback.location.postalCode,
                country: fallback.location.country,
                countryCode: fallback.location.countryCode,
                timeZone: fallback.location.timeZone,
                latitude: fallback.location.latitude,
                longitude: fallback.location.longitude,
                isCurrentLocation: fallback.location.isCurrentLocation
            ),
            fetchedAt: currentMetadata.date,
            expiresAt: currentMetadata.expirationDate,
            datasetMetadata: RichDatasetMetadata(
                airQuality: weather.airQuality.map {
                    metadata($0.metadata, location: fallback.location)
                },
                currentWeather: metadata(currentMetadata, location: fallback.location),
                forecastDaily: metadata(
                    weather.dailyForecast.metadata, location: fallback.location),
                forecastHourly: metadata(
                    weather.hourlyForecast.metadata, location: fallback.location),
                forecastNextHour: weather.minuteForecast.map {
                    metadata($0.metadata, location: fallback.location)
                },
                news: fallback.datasetMetadata.news,
                weatherAlerts: weather.weatherAlerts?.first.map {
                    metadata($0.metadata, location: fallback.location)
                },
                weatherChanges: weather.weatherChanges.map {
                    metadata($0.metadata, location: fallback.location)
                },
                historicalComparisons: envelope.historicalComparisons.map {
                    metadata($0.metadata, location: fallback.location)
                },
                locationInfo: fallback.datasetMetadata.locationInfo
            ),
            availability: availability(weather.availability),
            current: current(weather.currentWeather),
            airQuality: weather.airQuality.map(airQuality),
            alertDetailsURL: weather.weatherAlerts?.first?.detailsURL ?? fallback.alertDetailsURL,
            alerts: weather.weatherAlerts?.map(alert) ?? [],
            hourly: weather.hourlyForecast.forecast.map(hour),
            daily: weather.dailyForecast.forecast.enumerated().map { index, day in
                daily(day, next: weather.dailyForecast.forecast[safe: index + 1])
            },
            nextHour: weather.minuteForecast.map(nextHour),
            news: fallback.news,
            weatherChanges: weather.weatherChanges.map(changes),
            historicalComparisons: envelope.historicalComparisons?.comparisons.map(history) ?? [],
            dataNotice: fallback.dataNotice
        )
    }

    private func availability(_ value: WKAvailability) -> RichWeatherAvailability {
        RichWeatherAvailability(
            airQuality: availability(value.airQualityAvailability),
            alerts: availability(value.alertAvailability),
            nextHour: availability(value.minuteAvailability)
        )
    }

    private func availability(_ value: String) -> RichAvailabilityStatus {
        RichAvailabilityStatus(rawValue: value) ?? .unknown
    }

    private func current(_ value: WKCurrent) -> RichCurrentConditions {
        RichCurrentConditions(
            asOf: value.date,
            condition: condition(
                value.condition, symbol: value.symbolName, daylight: value.isDaylight),
            daylight: value.isDaylight,
            temperatureCelsius: value.temperature.temperatureCelsius,
            feelsLikeCelsius: value.apparentTemperature.temperatureCelsius,
            dewPointCelsius: value.dewPoint.temperatureCelsius,
            humidityPercent: percent(value.humidity),
            cloudCoverPercent: percent(value.cloudCover),
            cloudCoverLowAltitudePercent: percent(
                value.cloudCoverByAltitude?.low ?? value.cloudCoverLow),
            cloudCoverMidAltitudePercent: percent(
                value.cloudCoverByAltitude?.medium ?? value.cloudCoverMid),
            cloudCoverHighAltitudePercent: percent(
                value.cloudCoverByAltitude?.high ?? value.cloudCoverHigh),
            uvIndex: value.uvIndex.value,
            pressureMillibars: value.pressure.pressureMillibars,
            pressureTrend: coded(value.pressureTrend, names: ["rising", "falling", "steady"]),
            visibilityMeters: value.visibility.lengthMeters,
            windDirectionDegrees: Int(value.wind.direction.value.rounded()),
            windSpeedMetersPerSecond: value.wind.speed.speedMetersPerSecond,
            windGustMetersPerSecond: value.wind.gust?.speedMetersPerSecond ?? 0,
            perceivedPrecipitationIntensityMillimetersPerHour: value.apparentPrecipitationIntensity
                .value,
            precipitationIntensityMillimetersPerHour: value.precipitationIntensity
                .intensityMillimetersPerHour,
            precipitationAmountPastHourMillimeters: value.pastHourPrecipitationAmountByType?
                .precipitation?.lengthMillimeters ?? 0,
            precipitationAmountPast6HoursMillimeters: value.pastSixHoursPrecipitationAmountByType?
                .precipitation?.lengthMillimeters ?? 0,
            precipitationAmountPast24HoursMillimeters: value
                .pastTwentyFourHoursPrecipitationAmountByType?.precipitation?.lengthMillimeters
                ?? 0,
            precipitationAmountNextHourMillimeters: value.nextHourPrecipitationAmountByType?
                .precipitation?.lengthMillimeters ?? 0,
            precipitationAmountNext6HoursMillimeters: value.nextSixHoursPrecipitationAmountByType?
                .precipitation?.lengthMillimeters ?? 0,
            precipitationAmountNext24HoursMillimeters: value
                .nextTwentyFourHoursPrecipitationAmountByType?.precipitation?.lengthMillimeters
                ?? 0,
            snowfallAmountPastHourMillimeters: value.pastHourPrecipitationAmountByType?
                .snowfallAmount?.amount.lengthMillimeters ?? 0,
            snowfallAmountPast6HoursMillimeters: value.pastSixHoursPrecipitationAmountByType?
                .snowfallAmount?.amount.lengthMillimeters ?? 0,
            snowfallAmountPast24HoursMillimeters: value
                .pastTwentyFourHoursPrecipitationAmountByType?.snowfallAmount?.amount
                .lengthMillimeters ?? 0,
            snowfallAmountNextHourMillimeters: value.nextHourPrecipitationAmountByType?
                .snowfallAmount?.amount.lengthMillimeters ?? 0,
            snowfallAmountNext6HoursMillimeters: value.nextSixHoursPrecipitationAmountByType?
                .snowfallAmount?.amount.lengthMillimeters ?? 0,
            snowfallAmountNext24HoursMillimeters: value
                .nextTwentyFourHoursPrecipitationAmountByType?.snowfallAmount?.amount
                .lengthMillimeters ?? 0,
            precipitationByTypePastHour: ranges(value.pastHourPrecipitationAmountByType),
            precipitationByTypePast6Hours: ranges(value.pastSixHoursPrecipitationAmountByType),
            precipitationByTypePast24Hours: ranges(
                value.pastTwentyFourHoursPrecipitationAmountByType),
            precipitationByTypeNextHour: ranges(value.nextHourPrecipitationAmountByType),
            precipitationByTypeNext6Hours: ranges(value.nextSixHoursPrecipitationAmountByType),
            precipitationByTypeNext24Hours: ranges(
                value.nextTwentyFourHoursPrecipitationAmountByType)
        )
    }

    private func hour(_ value: WKHour) -> RichHourlyForecast {
        RichHourlyForecast(
            startsAt: value.date,
            condition: condition(
                value.condition, symbol: value.symbolName, daylight: value.isDaylight),
            daylight: value.isDaylight,
            temperatureCelsius: value.temperature.temperatureCelsius,
            feelsLikeCelsius: value.apparentTemperature.temperatureCelsius,
            dewPointCelsius: value.dewPoint.temperatureCelsius,
            humidityPercent: percent(value.humidity),
            cloudCoverPercent: percent(value.cloudCover),
            cloudCoverLowAltitudePercent: percent(
                value.cloudCoverByAltitude?.low ?? value.cloudCoverLow),
            cloudCoverMidAltitudePercent: percent(
                value.cloudCoverByAltitude?.medium ?? value.cloudCoverMid),
            cloudCoverHighAltitudePercent: percent(
                value.cloudCoverByAltitude?.high ?? value.cloudCoverHigh),
            uvIndex: value.uvIndex.value,
            visibilityMeters: value.visibility.lengthMeters,
            pressureMillibars: value.pressure.pressureMillibars,
            pressureTrend: coded(value.pressureTrend, names: ["rising", "falling", "steady"]),
            windDirectionDegrees: Int(value.wind.direction.value.rounded()),
            windSpeedMetersPerSecond: value.wind.speed.speedMetersPerSecond,
            windGustMetersPerSecond: value.wind.gust?.speedMetersPerSecond ?? 0,
            precipitationChancePercent: percent(value.precipitationChance),
            precipitationType: precipitation(value.precipitation),
            precipitationAmountMillimeters: value.precipitationAmount.lengthMillimeters,
            precipitationIntensityMillimetersPerHour: value.precipitationIntensity?
                .intensityMillimetersPerHour ?? 0,
            perceivedPrecipitationIntensityMillimetersPerHour: value.apparentPrecipitationIntensity
                .value,
            snowfallAmountMillimeters: value.snowfallAmount.lengthMillimeters,
            snowfallIntensityMillimetersPerHour: 0
        )
    }

    private func daily(_ value: WKDay, next: WKDay?) -> RichDailyForecast {
        let endsAt = next?.date ?? value.date.addingTimeInterval(86_400)
        return RichDailyForecast(
            startsAt: value.date,
            endsAt: endsAt,
            condition: condition(value.condition, symbol: value.symbolName, daylight: true),
            temperatureMinCelsius: value.lowTemperature.temperatureCelsius,
            temperatureMaxCelsius: value.highTemperature.temperatureCelsius,
            humidityMinPercent: percent(value.humidityMin ?? value.minimumHumidity),
            humidityMaxPercent: percent(value.humidityMax ?? value.maximumHumidity),
            precipitationChancePercent: percent(value.precipitationChance),
            precipitationType: precipitation(value.precipitation),
            precipitationAmountMillimeters: value.precipitationAmountByType?.precipitation?
                .lengthMillimeters ?? value.rainfallAmount.lengthMillimeters,
            precipitationByType: ranges(value.precipitationAmountByType),
            snowfallAmountMillimeters: value.snowfallAmount.lengthMillimeters,
            uvIndexMax: value.uvIndex.value,
            windSpeedAverageMetersPerSecond: value.windSpeedAvg?.speedMetersPerSecond
                ?? value.wind.speed.speedMetersPerSecond,
            windSpeedMaxMetersPerSecond: value.windSpeedMax?.speedMetersPerSecond
                ?? value.highWindSpeed.speedMetersPerSecond,
            windGustMaxMetersPerSecond: value.windGustSpeedMax?.speedMetersPerSecond ?? value.wind
                .gust?.speedMetersPerSecond ?? 0,
            visibilityMinMeters: value.visibilityMin ?? value.minimumVisibility,
            visibilityMaxMeters: value.visibilityMax ?? value.maximumVisibility,
            sunrise: value.sun.sunrise,
            sunriseCivil: value.sun.civilDawn,
            sunriseNautical: value.sun.nauticalDawn,
            sunriseAstronomical: value.sun.astronomicalDawn,
            sunset: value.sun.sunset,
            sunsetCivil: value.sun.civilDusk,
            sunsetNautical: value.sun.nauticalDusk,
            sunsetAstronomical: value.sun.astronomicalDusk,
            solarMidnight: value.sun.solarMidnight,
            solarNoon: value.sun.solarNoon,
            moonrise: value.moon.moonrise,
            moonset: value.moon.moonset,
            moonPhase: coded(value.moon.phase, names: moonPhases),
            temperatureMaxAt: value.highTemperatureTime,
            temperatureMinAt: value.lowTemperatureTime,
            daytime: value.daytimeForecast.map(dayPart),
            overnight: value.overnightForecast.map(dayPart),
            restOfDay: value.restOfDayForecast.map(dayPart)
        )
    }

    private func dayPart(_ value: WKDayPart) -> RichDayPartForecast {
        RichDayPartForecast(
            startsAt: value.forecastStart,
            endsAt: value.forecastEnd,
            condition: condition(
                value.condition, symbol: value.symbolName, daylight: value.isDaylight),
            daylight: value.isDaylight,
            cloudCoverPercent: percent(value.cloudCover),
            cloudCoverLowAltitudePercent: percent(value.cloudCoverByAltitude?.low),
            cloudCoverMidAltitudePercent: percent(value.cloudCoverByAltitude?.medium),
            cloudCoverHighAltitudePercent: percent(value.cloudCoverByAltitude?.high),
            humidityPercent: percent(value.humidity),
            humidityMinPercent: percent(value.minimumHumidity),
            humidityMaxPercent: percent(value.maximumHumidity),
            precipitationAmountMillimeters: value.precipitationAmountByType?.precipitation?
                .lengthMillimeters ?? 0,
            precipitationByType: ranges(value.precipitationAmountByType),
            precipitationChancePercent: percent(value.precipitationChance),
            precipitationType: precipitation(value.precipitation),
            snowfallAmountMillimeters: value.precipitationAmountByType?.snowfallAmount?.amount
                .lengthMillimeters ?? 0,
            temperatureMinCelsius: value.lowTemperature.temperatureCelsius,
            temperatureMaxCelsius: value.highTemperature.temperatureCelsius,
            temperatureApparentMinCelsius: value.lowApparentTemperature?.temperatureCelsius
                ?? value.lowTemperature.temperatureCelsius,
            temperatureApparentMaxCelsius: value.highApparentTemperature?.temperatureCelsius
                ?? value.highTemperature.temperatureCelsius,
            visibilityMinMeters: value.minimumVisibility.lengthMeters,
            visibilityMaxMeters: value.maximumVisibility.lengthMeters,
            windDirectionDegrees: Int(value.wind.direction.value.rounded()),
            windSpeedMetersPerSecond: value.wind.speed.speedMetersPerSecond,
            windSpeedMaxMetersPerSecond: value.highWindSpeed.speedMetersPerSecond,
            windGustMaxMetersPerSecond: value.wind.gust?.speedMetersPerSecond ?? 0,
            uvIndexMin: value.minimumUVIndex.value,
            uvIndexMax: value.maximumUVIndex.value,
            precipitationIntensityMaxMillimetersPerHour: value.precipitationIntensityMax.value,
            perceivedPrecipitationIntensityMaxMillimetersPerHour: value
                .perceivedPrecipitationIntensityMax.value
        )
    }

    private func nextHour(_ value: WKMinuteForecast) -> RichNextHourForecast {
        RichNextHourForecast(
            startsAt: value.forecast.first?.date,
            endsAt: value.forecast.last?.date.addingTimeInterval(60),
            conditions: [],
            summaries: value.minuteSummaries.map {
                RichForecastPeriodSummary(
                    startsAt: $0.date,
                    endsAt: $0.expirationDate,
                    condition: precipitation($0.precipitation),
                    precipitationChancePercent: percent($0.precipitationChance),
                    precipitationIntensityMillimetersPerHour: $0.apparentPrecipitationIntensity
                        .value
                )
            },
            minutes: value.forecast.map {
                RichMinuteForecast(
                    startsAt: $0.date,
                    precipitationChancePercent: percent($0.precipitationChance),
                    precipitationIntensityMillimetersPerHour: $0.precipitationIntensity
                        .intensityMillimetersPerHour,
                    perceivedPrecipitationIntensityMillimetersPerHour: $0
                        .apparentPrecipitationIntensity.value
                )
            }
        )
    }

    private func airQuality(_ value: WKAirQuality) -> RichAirQuality {
        let currentCategory = airQualityCategory(value.currentScaleCategory)
        let scaleRange = value.scale.range ?? []
        let attribution = value.metadata.attribution?.storage
        return RichAirQuality(
            index: value.index,
            scale: value.scale.shortDisplayName ?? value.scale.displayName ?? value.scaleIdentifier,
            categoryIndex: value.currentScaleCategory.number,
            isSignificant: value.isSignificant,
            primaryPollutant: pollutant(
                WeatherKitPollutantNormalizer.primaryName(value.primaryPollutant?.kind.name)
            ),
            previousDayComparison: coded(
                value.previousDayComparison.name,
                names: ["unknown", "muchWorse", "worse", "same", "better", "muchBetter"]
            ),
            pollutants: value.pollutants.values.map(livePollutant).sorted {
                $0.pollutant.name < $1.pollutant.name
            },
            scaleDetails: RichAirQualityScale(
                identifier: value.scale.identifier ?? value.scaleIdentifier,
                name: value.scale.longDisplayName ?? value.scale.displayName,
                shortName: value.scale.shortDisplayName,
                minimumIndex: scaleRange.first,
                maximumIndex: scaleRange.last,
                isNumerical: value.scale.isNumerical,
                categories: value.scale.categories.map(airQualityCategory)
            ),
            category: currentCategory,
            providerName: value.providerAttribution?.name ?? attribution?.serviceName,
            learnMoreURL: value.learnMoreURL ?? attribution?.sourceURL,
            measuredAt: value.measurementDate ?? value.metadata.date,
            expiresAt: value.expirationDate ?? value.metadata.expirationDate
        )
    }

    private func airQualityCategory(_ value: WKAirQualityCategory) -> RichAirQualityCategory {
        RichAirQualityCategory(
            index: value.number,
            name: value.description,
            minimumIndex: value.range.first ?? value.number,
            maximumIndex: value.range.last ?? value.number,
            recommendation: value.recommendation,
            color: value.color,
            symbolName: value.glyph
        )
    }

    private func livePollutant(_ value: WKPollutant) -> RichPollutant {
        let (amount, unit) = WeatherKitPollutantNormalizer.normalize(
            amount: value.amount.data.value,
            displayUnit: value.displayUnit.name
        )
        return RichPollutant(
            pollutant: pollutant(value.kind.name),
            amount: amount,
            unit: unit
        )
    }

    private func alert(_ value: WKAlert) -> RichWeatherAlert {
        RichWeatherAlert(
            id: value.id,
            areaID: nil,
            areaName: nil,
            attributionURL: value.detailsURL,
            description: value.description,
            eventToken: nil,
            phenomenon: value.summary,
            source: value.source,
            eventSource: value.source,
            countryCode: nil,
            detailsURL: value.detailsURL,
            effectiveAt: value.date,
            expiresAt: value.expirationDate,
            issuedAt: value.issuedDate,
            eventStartsAt: value.onsetTime,
            eventEndsAt: value.expirationDate,
            severity: coded(
                value.severity, names: ["unknown", "extreme", "severe", "moderate", "minor"]),
            significance: CodedValue(code: 0, name: "unknown"),
            urgency: CodedValue(code: 0, name: "unknown"),
            certainty: CodedValue(code: 0, name: "unknown"),
            importance: coded(value.importance, names: ["normal", "low", "high"]),
            responses: [],
            area: nil,
            eventTexts: [RichLocalizedMessage(language: nil, message: value.summary)]
        )
    }

    private func changes(_ value: WKChanges) -> RichWeatherChanges {
        let start = value.changes.first?.date ?? value.metadata.date
        let end =
            value.changes.last?.date.addingTimeInterval(86_400) ?? value.metadata.expirationDate
        return RichWeatherChanges(
            forecastStartsAt: start,
            forecastEndsAt: end,
            changes: value.changes.map {
                RichTrendDeviation(
                    forecastStartsAt: $0.date,
                    forecastEndsAt: $0.date.addingTimeInterval(86_400),
                    maxTemperatureChange: direction($0.highTemperature.name),
                    minTemperatureChange: direction($0.lowTemperature.name),
                    daytimePrecipitationChange: direction($0.dayPrecipitationAmount.name),
                    nighttimePrecipitationChange: direction($0.nightPrecipitationAmount.name)
                )
            }
        )
    }

    private func history(_ value: WKHistoricalComparison) -> RichHistoricalComparison {
        RichHistoricalComparison(
            condition: coded(
                value.kind, names: ["temperatureMin", "temperatureMax", "precipitation", "snow"]),
            currentValue: value.trend.currentValue.value,
            baselineValue: value.trend.baseline.value.value,
            deviation: coded(
                value.trend.deviation.name,
                names: ["muchHigher", "higher", "normal", "lower", "muchLower"]),
            baselineType: coded(value.trend.baseline.kind.name, names: ["mean"]),
            baselineStartsAt: value.trend.baseline.startDate.timeIntervalSince1970 == 0
                ? nil : value.trend.baseline.startDate
        )
    }

    private func metadata(_ value: WKMetadata, location: RichLocation) -> RichWeatherMetadata {
        let attribution = value.attribution?.storage
        return RichWeatherMetadata(
            attributionURL: attribution?.sourceURL ?? attribution?.legalPageURL,
            expiresAt: value.expirationDate,
            language: nil,
            latitude: location.latitude,
            longitude: location.longitude,
            providerLogo: attribution?.squareMarkURL,
            providerName: attribution?.serviceName ?? "Apple Weather",
            readAt: value.date,
            reportedAt: value.date,
            temporarilyUnavailable: false,
            sourceType: CodedValue(code: 1, name: "modeled")
        )
    }

    private func ranges(_ value: WKPrecipitationByType?) -> [RichPrecipitationRange] {
        guard let value else { return [] }
        return [
            range("rain", amount: value.rainfall),
            range("sleet", amount: value.sleet),
            range("hail", amount: value.hail),
            range("mixed", amount: value.mixed),
            range("snow", amount: value.snowfallAmount?.amount, snow: value.snowfallAmount),
        ].compactMap { $0 }
    }

    private func range(
        _ name: String,
        amount: WKMeasurement?,
        snow: WKSnowfallAmount? = nil
    ) -> RichPrecipitationRange? {
        guard let amount, amount.lengthMillimeters != 0 || snow != nil else { return nil }
        return RichPrecipitationRange(
            precipitationType: precipitation(name),
            expectedMillimeters: amount.lengthMillimeters,
            expectedSnowMillimeters: snow?.amount.lengthMillimeters ?? 0,
            minimumSnowMillimeters: snow?.minimum.lengthMillimeters ?? 0,
            maximumSnowMillimeters: snow?.maximum.lengthMillimeters ?? 0
        )
    }

    private func condition(_ name: String, symbol: String?, daylight: Bool) -> WeatherCode {
        let code = weatherConditions.firstIndex(of: name) ?? -1
        return WeatherCode(
            code: code,
            name: name,
            artwork: WeatherArtwork(
                kind: "sfSymbol",
                name: symbol ?? symbolName(for: name, daylight: daylight),
                renderingMode: "multicolor",
                emoji: emoji(for: name, daylight: daylight)
            )
        )
    }

    private func precipitation(_ name: String) -> CodedValue {
        coded(
            name,
            names: ["clear", "rain", "snow", "sleet", "hail", "precipitation", "mixed", "none"])
    }

    private func pollutant(_ name: String) -> CodedValue {
        coded(
            name,
            names: [
                "notAvailable", "c6h6", "nh3", "nmhc", "no", "no2", "nox", "ozone", "pm25", "so2",
                "pm10", "co", "trs", "pm2point5",
            ])
    }

    private func direction(_ name: String) -> CodedValue {
        coded(name, names: ["steady", "increase", "decrease"])
    }

    private func coded(_ name: String, names: [String]) -> CodedValue {
        CodedValue(code: names.firstIndex(of: name) ?? -1, name: name)
    }

    private func percent(_ value: Double?) -> Int {
        Int(((value ?? 0) * 100).rounded())
    }

    private func emoji(for condition: String, daylight: Bool) -> String {
        switch condition {
        case "clear": daylight ? "☀️" : "🌙"
        case "hot": "🥵"
        case "mostlyClear": daylight ? "🌤️" : "🌙"
        case "partlyCloudy", "mostlyCloudy": daylight ? "🌤️" : "☁️"
        case "cloudy": "☁️"
        case "drizzle", "sunShowers": "🌦️"
        case "rain", "heavyRain": "🌧️"
        case "freezingDrizzle", "freezingRain", "sleet", "wintryMix": "❄️"
        case "flurries", "snow", "heavySnow", "sunFlurries", "blizzard", "blowingSnow": "🌨️"
        case "isolatedThunderstorms", "scatteredThunderstorms", "strongStorms", "thunderstorms": "⛈️"
        case "tropicalStorm", "hurricane": "🌀"
        case "foggy", "haze", "smoky": "🌫️"
        case "windy", "breezy", "blowingDust": "💨"
        case "hail": "🌨️"
        case "frigid": "🥶"
        default: "🌡️"
        }
    }

    private func symbolName(for condition: String, daylight: Bool) -> String {
        switch condition {
        case "clear", "hot": daylight ? "sun.max.fill" : "moon.stars.fill"
        case "mostlyClear": daylight ? "sun.max.fill" : "moon.fill"
        case "partlyCloudy", "mostlyCloudy": daylight ? "cloud.sun.fill" : "cloud.moon.fill"
        case "cloudy": "cloud.fill"
        case "drizzle", "sunShowers": daylight ? "cloud.sun.rain.fill" : "cloud.moon.rain.fill"
        case "rain", "heavyRain": "cloud.rain.fill"
        case "freezingDrizzle", "freezingRain", "sleet", "wintryMix": "cloud.sleet.fill"
        case "flurries", "snow", "heavySnow", "sunFlurries": "cloud.snow.fill"
        case "blizzard", "blowingSnow": "wind.snow"
        case "isolatedThunderstorms", "scatteredThunderstorms", "strongStorms", "thunderstorms":
            "cloud.bolt.rain.fill"
        case "tropicalStorm", "hurricane": "hurricane"
        case "foggy": "cloud.fog.fill"
        case "haze", "smoky": "sun.haze.fill"
        case "windy", "breezy", "blowingDust": "wind"
        case "hail": "cloud.hail.fill"
        case "frigid": "thermometer.snowflake"
        default: "cloud.fill"
        }
    }
}

private let weatherConditions = [
    "clear", "blizzard", "blowingDust", "blowingSnow", "breezy", "cloudy", "drizzle",
    "flurries", "foggy", "freezingDrizzle", "freezingRain", "frigid", "hail", "haze",
    "heavyRain", "heavySnow", "hot", "hurricane", "isolatedThunderstorms", "mostlyClear",
    "mostlyCloudy", "partlyCloudy", "rain", "scatteredThunderstorms", "sleet", "smoky",
    "snow", "strongStorms", "sunFlurries", "sunShowers", "thunderstorms", "tropicalStorm",
    "windy", "wintryMix",
]

private let moonPhases = [
    "new", "waxingCrescent", "firstQuarter", "waxingGibbous", "full", "waningGibbous",
    "thirdQuarter", "waningCrescent",
]

private struct WKResponse: Decodable {
    let attribution: RichWeatherAttribution
    let locations: [WKEnvelope]
}

private struct WKEnvelope: Decodable {
    let latitude: Double
    let longitude: Double
    let weather: WKWeather
    let historicalComparisons: WKHistoricalComparisons?
}

private struct WKWeather: Decodable {
    let availability: WKAvailability
    let currentWeather: WKCurrent
    let hourlyForecast: WKForecast<WKHour>
    let dailyForecast: WKForecast<WKDay>
    let minuteForecast: WKMinuteForecast?
    let weatherAlerts: [WKAlert]?
    let airQuality: WKAirQuality?
    let weatherChanges: WKChanges?
}

private struct WKAvailability: Decodable {
    let airQualityAvailability: String
    let alertAvailability: String
    let minuteAvailability: String
}

private struct WKForecast<Value: Decodable>: Decodable {
    let forecast: [Value]
    let metadata: WKMetadata
}

private struct WKMetadata: Decodable {
    let attribution: WKAttributionContainer?
    let date: Date
    let expirationDate: Date
    let latitude: Double
    let longitude: Double
}

private struct WKAttributionContainer: Decodable {
    let storage: WKAttributionStorage
}

private struct WKAttributionStorage: Decodable {
    let serviceName: String
    let legalPageURL: String
    let sourceURL: String?
    let squareMarkURL: String?
}

private struct WKCurrent: Decodable {
    let date: Date
    let condition: String
    let symbolName: String?
    let isDaylight: Bool
    let temperature: WKMeasurement
    let apparentTemperature: WKMeasurement
    let dewPoint: WKMeasurement
    let humidity: Double
    let cloudCover: Double
    let cloudCoverLow: Double?
    let cloudCoverMid: Double?
    let cloudCoverHigh: Double?
    let cloudCoverByAltitude: WKCloudCover?
    let uvIndex: WKIndex
    let pressure: WKMeasurement
    let pressureTrend: String
    let visibility: WKMeasurement
    let wind: WKWind
    let apparentPrecipitationIntensity: WKIntensity
    let precipitationIntensity: WKMeasurement
    let pastHourPrecipitationAmountByType: WKPrecipitationByType?
    let pastSixHoursPrecipitationAmountByType: WKPrecipitationByType?
    let pastTwentyFourHoursPrecipitationAmountByType: WKPrecipitationByType?
    let nextHourPrecipitationAmountByType: WKPrecipitationByType?
    let nextSixHoursPrecipitationAmountByType: WKPrecipitationByType?
    let nextTwentyFourHoursPrecipitationAmountByType: WKPrecipitationByType?
    let metadata: WKMetadata
}

private struct WKHour: Decodable {
    let date: Date
    let condition: String
    let symbolName: String?
    let isDaylight: Bool
    let temperature: WKMeasurement
    let apparentTemperature: WKMeasurement
    let dewPoint: WKMeasurement
    let humidity: Double
    let cloudCover: Double
    let cloudCoverLow: Double?
    let cloudCoverMid: Double?
    let cloudCoverHigh: Double?
    let cloudCoverByAltitude: WKCloudCover?
    let uvIndex: WKIndex
    let visibility: WKMeasurement
    let pressure: WKMeasurement
    let pressureTrend: String
    let wind: WKWind
    let precipitationChance: Double
    let precipitation: String
    let precipitationAmount: WKMeasurement
    let precipitationIntensity: WKMeasurement?
    let apparentPrecipitationIntensity: WKIntensity
    let snowfallAmount: WKMeasurement
}

private struct WKDay: Decodable {
    let date: Date
    let condition: String
    let symbolName: String?
    let lowTemperature: WKMeasurement
    let highTemperature: WKMeasurement
    let lowTemperatureTime: Date?
    let highTemperatureTime: Date?
    let humidityMin: Double?
    let humidityMax: Double?
    let minimumHumidity: Double?
    let maximumHumidity: Double?
    let precipitationChance: Double
    let precipitation: String
    let precipitationAmountByType: WKPrecipitationByType?
    let rainfallAmount: WKMeasurement
    let snowfallAmount: WKMeasurement
    let uvIndex: WKIndex
    let wind: WKWind
    let highWindSpeed: WKMeasurement
    let windSpeedAvg: WKMeasurement?
    let windSpeedMax: WKMeasurement?
    let windGustSpeedMax: WKMeasurement?
    let visibilityMin: Double?
    let visibilityMax: Double?
    let minimumVisibility: Double
    let maximumVisibility: Double
    let sun: WKSun
    let moon: WKMoon
    let daytimeForecast: WKDayPart?
    let overnightForecast: WKDayPart?
    let restOfDayForecast: WKDayPart?
}

private struct WKDayPart: Decodable {
    let forecastStart: Date
    let forecastEnd: Date
    let condition: String
    let symbolName: String?
    let isDaylight: Bool
    let cloudCover: Double
    let cloudCoverByAltitude: WKCloudCover?
    let humidity: Double
    let minimumHumidity: Double
    let maximumHumidity: Double
    let precipitationChance: Double
    let precipitation: String
    let precipitationAmountByType: WKPrecipitationByType?
    let lowTemperature: WKMeasurement
    let highTemperature: WKMeasurement
    let lowApparentTemperature: WKMeasurement?
    let highApparentTemperature: WKMeasurement?
    let minimumVisibility: WKMeasurement
    let maximumVisibility: WKMeasurement
    let wind: WKWind
    let highWindSpeed: WKMeasurement
    let minimumUVIndex: WKIndex
    let maximumUVIndex: WKIndex
    let precipitationIntensityMax: WKIntensity
    let perceivedPrecipitationIntensityMax: WKIntensity
}

private struct WKMinuteForecast: Decodable {
    let forecast: [WKMinute]
    let minuteSummaries: [WKMinuteSummary]
    let metadata: WKMetadata
}

private struct WKMinute: Decodable {
    let date: Date
    let precipitationChance: Double
    let precipitationIntensity: WKMeasurement
    let apparentPrecipitationIntensity: WKIntensity
}

private struct WKMinuteSummary: Decodable {
    let date: Date
    let expirationDate: Date?
    let precipitation: String
    let precipitationChance: Double
    let apparentPrecipitationIntensity: WKIntensity
}

private struct WKAlert: Decodable {
    let id: String?
    let date: Date
    let expirationDate: Date
    let issuedDate: Date
    let onsetTime: Date?
    let description: String?
    let summary: String?
    let source: String?
    let detailsURL: String?
    let severity: String
    let importance: String
    let metadata: WKMetadata
}

private struct WKAirQuality: Decodable {
    let index: Int
    let scaleIdentifier: String?
    let isSignificant: Bool
    let currentScaleCategory: WKAirQualityCategory
    let primaryPollutant: WKPollutant?
    let previousDayComparison: WKCaseValue
    let scale: WKAirQualityScale
    let metadata: WKMetadata
    let pollutants: [String: WKPollutant]
    let providerAttribution: WKProviderAttribution?
    let learnMoreURL: String?
    let measurementDate: Date?
    let expirationDate: Date?
}

private struct WKAirQualityCategory: Decodable {
    let number: Int
    let description: String
    let range: [Int]
    let recommendation: String?
    let color: String?
    let glyph: String?
}
private struct WKAirQualityScale: Decodable {
    let identifier: String?
    let shortDisplayName: String?
    let displayName: String?
    let longDisplayName: String?
    let range: [Int]?
    let isNumerical: Bool?
    let categories: [WKAirQualityCategory]
}
private struct WKProviderAttribution: Decodable {
    let name: String
}
private struct WKPollutant: Decodable {
    let kind: WKCaseValue
    let amount: WKPollutantAmount
    let displayUnit: WKCaseValue
}
private struct WKPollutantAmount: Decodable {
    let data: WKMeasurement
}

private struct WKChanges: Decodable {
    let changes: [WKChange]
    let metadata: WKMetadata
}
private struct WKChange: Decodable {
    let date: Date
    let highTemperature: WKCaseValue
    let lowTemperature: WKCaseValue
    let dayPrecipitationAmount: WKCaseValue
    let nightPrecipitationAmount: WKCaseValue
}

private struct WKHistoricalComparisons: Decodable {
    let comparisons: [WKHistoricalComparison]
    let metadata: WKMetadata
}

private struct WKHistoricalComparison: Decodable {
    let kind: String
    let trend: WKTrend

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: WKDynamicKey.self)
        guard let key = container.allKeys.first else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Missing comparison kind"))
        }
        kind =
            [
                "lowTemperature": "temperatureMin", "highTemperature": "temperatureMax",
                "precipitationAmount": "precipitation", "snowfallAmount": "snow",
            ][key.stringValue] ?? key.stringValue
        trend = try container.decode(WKTrendBox.self, forKey: key)._0
    }
}

private struct WKTrendBox: Decodable { let _0: WKTrend }
private struct WKTrend: Decodable {
    let currentValue: WKMeasurement
    let baseline: WKBaseline
    let deviation: WKCaseValue
}
private struct WKBaseline: Decodable {
    let kind: WKCaseValue
    let value: WKMeasurement
    let startDate: Date
}

private struct WKCloudCover: Decodable {
    let low: Double
    let medium: Double
    let high: Double
}

private struct WKWind: Decodable {
    let direction: WKMeasurement
    let speed: WKMeasurement
    let gust: WKMeasurement?
}

private struct WKIndex: Decodable { let value: Int }
private struct WKIntensity: Decodable { let value: Double }

private struct WKMeasurement: Decodable {
    let value: Double
    let unit: WKUnit

    var baseValue: Double { value * unit.converter.coefficient + unit.converter.constant }
    var temperatureCelsius: Double { baseValue - 273.15 }
    var speedMetersPerSecond: Double { baseValue }
    var lengthMeters: Double { baseValue }
    var lengthMillimeters: Double { baseValue * 1_000 }
    var pressureMillibars: Double { baseValue / 100 }
    var intensityMillimetersPerHour: Double { baseValue * 3_600_000 }
}
private struct WKUnit: Decodable { let converter: WKConverter }
private struct WKConverter: Decodable {
    let coefficient: Double
    let constant: Double
}

private struct WKPrecipitationByType: Decodable {
    let precipitation: WKMeasurement?
    let rainfall: WKMeasurement?
    let sleet: WKMeasurement?
    let hail: WKMeasurement?
    let mixed: WKMeasurement?
    let snowfallAmount: WKSnowfallAmount?
}

private struct WKSnowfallAmount: Decodable {
    let amount: WKMeasurement
    let minimum: WKMeasurement
    let maximum: WKMeasurement
}

private struct WKSun: Decodable {
    let sunrise: Date?
    let sunset: Date?
    let civilDawn: Date?
    let civilDusk: Date?
    let nauticalDawn: Date?
    let nauticalDusk: Date?
    let astronomicalDawn: Date?
    let astronomicalDusk: Date?
    let solarMidnight: Date?
    let solarNoon: Date?
}

private struct WKMoon: Decodable {
    let phase: String
    let moonrise: Date?
    let moonset: Date?
}

private struct WKCaseValue: Decodable {
    let name: String

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: WKDynamicKey.self)
        name = container.allKeys.first?.stringValue ?? "unknown"
    }
}

private struct WKDynamicKey: CodingKey {
    let stringValue: String
    let intValue: Int?
    init?(stringValue: String) {
        self.stringValue = stringValue
        intValue = nil
    }
    init?(intValue: Int) {
        self.intValue = intValue
        stringValue = String(intValue)
    }
}

extension Array {
    fileprivate subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
