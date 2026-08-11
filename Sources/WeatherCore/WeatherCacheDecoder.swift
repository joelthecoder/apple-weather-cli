import Foundation

public struct WeatherCacheDecoder: Sendable {
    public init() {}

    public func decode(
        _ data: Data,
        latitude: Double,
        longitude: Double,
        timeZone: String?,
        fallbackName: String? = nil
    ) throws -> RichLocationWeather {
        let root = try FlatBufferReader(data: data).root()
        let currentMetadata = metadata(from: root.table(1))
        let info = root.table(9)
        let location = RichLocation(
            name: info?.string(4) ?? info?.string(1) ?? fallbackName,
            secondaryName: info?.string(5),
            formattedAddress: nil,
            countryCode: info?.string(2),
            timeZone: info?.string(3) ?? timeZone,
            latitude: latitude,
            longitude: longitude,
            isCurrentLocation: nil
        )

        return RichLocationWeather(
            location: location,
            fetchedAt: currentMetadata?.readAt,
            expiresAt: currentMetadata?.expiresAt,
            datasetMetadata: RichDatasetMetadata(
                airQuality: metadata(from: root.table(0)),
                currentWeather: currentMetadata,
                forecastDaily: metadata(from: root.table(2)),
                forecastHourly: metadata(from: root.table(3)),
                forecastNextHour: metadata(from: root.table(4)),
                news: metadata(from: root.table(5)),
                weatherAlerts: metadata(from: root.table(6)),
                weatherChanges: metadata(from: root.table(7)),
                historicalComparisons: metadata(from: root.table(8)),
                locationInfo: metadata(from: info)
            ),
            current: root.table(1).map(current),
            airQuality: root.table(0).map(airQuality),
            alertDetailsURL: root.table(6)?.string(1),
            alerts: alerts(root.table(6)),
            hourly: hourly(root.table(3)),
            daily: daily(root.table(2)),
            nextHour: nextHour(root.table(4)),
            news: news(root.table(5)),
            weatherChanges: root.table(7).map(weatherChanges),
            historicalComparisons: historicalComparisons(root.table(8)),
            dataNotice: root.table(13).map(dataNotice)
        )
    }

    private func current(_ table: FlatBufferReader.Table) -> RichCurrentConditions {
        RichCurrentConditions(
            asOf: date(table.uint32(1)),
            condition: weatherCode(table.uint8(6), daylight: table.bool(7)),
            daylight: table.bool(7),
            temperatureCelsius: double(table.float(31)),
            feelsLikeCelsius: double(table.float(32)),
            dewPointCelsius: double(table.float(34)),
            humidityPercent: percent(table.int8(8)),
            cloudCoverPercent: percent(table.int8(2)),
            cloudCoverLowAltitudePercent: percent(table.int8(3)),
            cloudCoverMidAltitudePercent: percent(table.int8(4)),
            cloudCoverHighAltitudePercent: percent(table.int8(5)),
            uvIndex: Int(table.uint8(35)),
            pressureMillibars: double(table.float(23)),
            pressureTrend: coded(table.uint8(24), names: ["rising", "falling", "steady"]),
            visibilityMeters: double(table.float(36)),
            windDirectionDegrees: Int(table.uint16(37)),
            windSpeedMetersPerSecond: double(table.float(39)),
            windGustMetersPerSecond: double(table.float(38)),
            perceivedPrecipitationIntensityMillimetersPerHour: double(table.float(9)),
            precipitationIntensityMillimetersPerHour: double(table.float(22)),
            precipitationAmountPastHourMillimeters: double(table.float(10)),
            precipitationAmountPast6HoursMillimeters: double(table.float(11)),
            precipitationAmountPast24HoursMillimeters: double(table.float(12)),
            precipitationAmountNextHourMillimeters: double(table.float(13)),
            precipitationAmountNext6HoursMillimeters: double(table.float(14)),
            precipitationAmountNext24HoursMillimeters: double(table.float(15)),
            snowfallAmountPastHourMillimeters: double(table.float(25)),
            snowfallAmountPast6HoursMillimeters: double(table.float(26)),
            snowfallAmountPast24HoursMillimeters: double(table.float(27)),
            snowfallAmountNextHourMillimeters: double(table.float(28)),
            snowfallAmountNext6HoursMillimeters: double(table.float(29)),
            snowfallAmountNext24HoursMillimeters: double(table.float(30)),
            precipitationByTypePastHour: precipitationRanges(table.tables(19)),
            precipitationByTypePast6Hours: precipitationRanges(table.tables(20)),
            precipitationByTypePast24Hours: precipitationRanges(table.tables(21)),
            precipitationByTypeNextHour: precipitationRanges(table.tables(16)),
            precipitationByTypeNext6Hours: precipitationRanges(table.tables(17)),
            precipitationByTypeNext24Hours: precipitationRanges(table.tables(18))
        )
    }

    private func airQuality(_ table: FlatBufferReader.Table) -> RichAirQuality {
        RichAirQuality(
            index: Int(table.uint16(2)),
            scale: table.string(7),
            categoryIndex: Int(table.uint8(1)),
            isSignificant: table.bool(3),
            primaryPollutant: pollutantType(table.uint8(6)),
            previousDayComparison: coded(
                table.uint8(5),
                names: ["unknown", "muchWorse", "worse", "same", "better", "muchBetter"]
            ),
            pollutants: table.tables(4).map { pollutant in
                RichPollutant(
                    pollutant: pollutantType(pollutant.uint8(0)),
                    amount: double(pollutant.float(1)),
                    unit: coded(
                        pollutant.uint8(2),
                        names: ["partsPerBillion", "microgramsPerCubicMeter"]
                    )
                )
            }
        )
    }

    private func alerts(_ collection: FlatBufferReader.Table?) -> [RichWeatherAlert] {
        collection?.tables(2).map { alert in
            RichWeatherAlert(
                id: uuid(alert.table(0)),
                areaID: alert.string(1),
                areaName: alert.string(2),
                attributionURL: alert.string(3),
                description: alert.string(5),
                eventToken: alert.string(6),
                phenomenon: alert.string(13),
                source: alert.string(16),
                eventSource: alert.string(17),
                countryCode: alert.string(4),
                detailsURL: alert.string(12),
                effectiveAt: date(alert.uint32(7)),
                expiresAt: date(alert.uint32(8)),
                issuedAt: date(alert.uint32(9)),
                eventStartsAt: alert.optionalUInt32(10).map(date),
                eventEndsAt: alert.optionalUInt32(11).map(date),
                severity: coded(
                    alert.uint8(14), names: ["unknown", "extreme", "severe", "moderate", "minor"]
                ),
                significance: coded(
                    alert.uint8(15),
                    names: [
                        "unknown", "watch", "bulletin", "emergency", "extreme", "forecast",
                        "localAlerts", "message", "outlook", "report", "statement", "warning",
                        "advisory",
                    ]
                ),
                urgency: coded(
                    alert.uint8(18),
                    names: ["unknown", "immediate", "expected", "future", "past"]
                ),
                certainty: coded(
                    alert.uint8(19),
                    names: ["unknown", "observed", "likely", "possible", "unlikely"]
                ),
                importance: coded(
                    alert.uint8(20), names: ["normal", "low", "high"]
                ),
                responses: alert.uint8s(21).map {
                    coded(
                        $0,
                        names: [
                            "none", "shelter", "evacuate", "prepare", "execute", "avoid",
                            "monitor", "assess", "allClear",
                        ]
                    )
                },
                area: alert.string(22),
                eventTexts: alert.tables(23).map {
                    RichLocalizedMessage(language: $0.string(0), message: $0.string(1))
                }
            )
        } ?? []
    }

    private func hourly(_ forecast: FlatBufferReader.Table?) -> [RichHourlyForecast] {
        forecast?.tables(1).map { hour in
            RichHourlyForecast(
                startsAt: date(hour.uint32(0)),
                condition: weatherCode(hour.uint8(5), daylight: hour.bool(6)),
                daylight: hour.bool(6),
                temperatureCelsius: double(hour.float(17)),
                feelsLikeCelsius: double(hour.float(18)),
                dewPointCelsius: double(hour.float(20)),
                humidityPercent: percent(hour.int8(7)),
                cloudCoverPercent: percent(hour.int8(1)),
                cloudCoverLowAltitudePercent: percent(hour.int8(2)),
                cloudCoverMidAltitudePercent: percent(hour.int8(3)),
                cloudCoverHighAltitudePercent: percent(hour.int8(4)),
                uvIndex: Int(hour.uint8(21)),
                visibilityMeters: double(hour.float(22)),
                pressureMillibars: double(hour.float(13)),
                pressureTrend: coded(hour.uint8(14), names: ["rising", "falling", "steady"]),
                windDirectionDegrees: Int(hour.uint16(23)),
                windSpeedMetersPerSecond: double(hour.float(25)),
                windGustMetersPerSecond: double(hour.float(24)),
                precipitationChancePercent: percent(hour.int8(11)),
                precipitationType: precipitationType(hour.uint8(12)),
                precipitationAmountMillimeters: double(hour.float(9)),
                precipitationIntensityMillimetersPerHour: double(hour.float(10)),
                perceivedPrecipitationIntensityMillimetersPerHour: double(hour.float(8)),
                snowfallAmountMillimeters: double(hour.float(16)),
                snowfallIntensityMillimetersPerHour: double(hour.float(15))
            )
        } ?? []
    }

    private func daily(_ forecast: FlatBufferReader.Table?) -> [RichDailyForecast] {
        forecast?.tables(1).map { day in
            RichDailyForecast(
                startsAt: date(day.uint32(0)),
                endsAt: date(day.uint32(1)),
                condition: weatherCode(day.uint8(2), daylight: true),
                temperatureMinCelsius: double(day.float(26)),
                temperatureMaxCelsius: double(day.float(24)),
                humidityMinPercent: percent(day.int8(4)),
                humidityMaxPercent: percent(day.int8(3)),
                precipitationChancePercent: percent(day.int8(11)),
                precipitationType: precipitationType(day.uint8(12)),
                precipitationAmountMillimeters: double(day.float(9)),
                precipitationByType: precipitationRanges(day.tables(10)),
                snowfallAmountMillimeters: double(day.float(13)),
                uvIndexMax: Int(day.uint8(5)),
                windSpeedAverageMetersPerSecond: double(day.float(29)),
                windSpeedMaxMetersPerSecond: double(day.float(30)),
                windGustMaxMetersPerSecond: double(day.float(28)),
                visibilityMinMeters: double(day.float(32)),
                visibilityMaxMeters: double(day.float(31)),
                sunrise: day.optionalUInt32(16).map(date),
                sunriseCivil: day.optionalUInt32(17).map(date),
                sunriseNautical: day.optionalUInt32(18).map(date),
                sunriseAstronomical: day.optionalUInt32(19).map(date),
                sunset: day.optionalUInt32(20).map(date),
                sunsetCivil: day.optionalUInt32(21).map(date),
                sunsetNautical: day.optionalUInt32(22).map(date),
                sunsetAstronomical: day.optionalUInt32(23).map(date),
                solarMidnight: day.optionalUInt32(14).map(date),
                solarNoon: day.optionalUInt32(15).map(date),
                moonrise: day.optionalUInt32(7).map(date),
                moonset: day.optionalUInt32(8).map(date),
                moonPhase: coded(
                    day.uint8(6),
                    names: [
                        "new", "waxingCrescent", "firstQuarter", "waxingGibbous", "full",
                        "waningGibbous", "thirdQuarter", "waningCrescent",
                    ]
                ),
                temperatureMaxAt: day.optionalUInt32(25).map(date),
                temperatureMinAt: day.optionalUInt32(27).map(date),
                daytime: day.table(33).map(dayPart),
                overnight: day.table(34).map(dayPart),
                restOfDay: day.table(35).map(dayPart)
            )
        } ?? []
    }

    private func dayPart(_ part: FlatBufferReader.Table) -> RichDayPartForecast {
        RichDayPartForecast(
            startsAt: date(part.uint32(0)),
            endsAt: date(part.uint32(1)),
            condition: weatherCode(part.uint8(6), daylight: part.bool(29)),
            daylight: part.bool(29),
            cloudCoverPercent: percent(part.int8(2)),
            cloudCoverLowAltitudePercent: percent(part.int8(3)),
            cloudCoverMidAltitudePercent: percent(part.int8(4)),
            cloudCoverHighAltitudePercent: percent(part.int8(5)),
            humidityPercent: percent(part.int8(7)),
            humidityMinPercent: percent(part.int8(9)),
            humidityMaxPercent: percent(part.int8(8)),
            precipitationAmountMillimeters: double(part.float(10)),
            precipitationByType: precipitationRanges(part.tables(11)),
            precipitationChancePercent: percent(part.int8(12)),
            precipitationType: precipitationType(part.uint8(13)),
            snowfallAmountMillimeters: double(part.float(14)),
            temperatureMinCelsius: double(part.float(16)),
            temperatureMaxCelsius: double(part.float(15)),
            temperatureApparentMinCelsius: double(part.float(27)),
            temperatureApparentMaxCelsius: double(part.float(28)),
            visibilityMinMeters: double(part.float(18)),
            visibilityMaxMeters: double(part.float(17)),
            windDirectionDegrees: Int(part.uint16(19)),
            windSpeedMetersPerSecond: double(part.float(21)),
            windSpeedMaxMetersPerSecond: double(part.float(22)),
            windGustMaxMetersPerSecond: double(part.float(20)),
            uvIndexMin: Int(part.uint8(25)),
            uvIndexMax: Int(part.uint8(26)),
            precipitationIntensityMaxMillimetersPerHour: double(part.float(23)),
            perceivedPrecipitationIntensityMaxMillimetersPerHour: double(part.float(24))
        )
    }

    private func nextHour(_ forecast: FlatBufferReader.Table?) -> RichNextHourForecast? {
        guard let forecast else { return nil }
        return RichNextHourForecast(
            startsAt: forecast.optionalUInt32(3).map(date),
            endsAt: forecast.optionalUInt32(4).map(date),
            conditions: forecast.tables(1).map { condition in
                RichForecastCondition(
                    startsAt: date(condition.uint32(0)),
                    endsAt: condition.optionalUInt32(1).map(date),
                    forecastToken: coded(
                        condition.uint8(2),
                        names: ["clear", "start", "stop", "startStop", "stopStart", "constant"]
                    ),
                    parameters: condition.tables(5).map {
                        RichPrecipitationConditionParameter(
                            type: coded($0.uint8(0), names: ["firstAt", "secondAt"]),
                            date: date($0.uint32(1))
                        )
                    },
                    beginCondition: precipitationCondition(condition.uint8(3)),
                    endCondition: precipitationCondition(condition.uint8(4))
                )
            },
            summaries: forecast.tables(2).map { summary in
                RichForecastPeriodSummary(
                    startsAt: date(summary.uint32(0)),
                    endsAt: summary.optionalUInt32(1).map(date),
                    condition: precipitationType(summary.uint8(2)),
                    precipitationChancePercent: percent(summary.int8(3)),
                    precipitationIntensityMillimetersPerHour: double(summary.float(4))
                )
            },
            minutes: forecast.tables(5).map { minute in
                RichMinuteForecast(
                    startsAt: date(minute.uint32(0)),
                    precipitationChancePercent: percent(minute.int8(1)),
                    precipitationIntensityMillimetersPerHour: double(minute.float(2)),
                    perceivedPrecipitationIntensityMillimetersPerHour: double(minute.float(3))
                )
            }
        )
    }

    private func news(_ news: FlatBufferReader.Table?) -> [RichNewsPlacement] {
        news?.tables(1).map { placement in
            RichNewsPlacement(
                priority: Int(placement.uint8(0)),
                placement: coded(
                    placement.uint8(2),
                    names: [
                        "airPressureDetails", "airQualityDetails", "humidityDetails",
                        "moonDetails", "precipitationDetails", "precipitationTrendDetail",
                        "severeWeather", "sunriseSunsetDetails", "temperatureDetails",
                        "temperatureFeelsLikeDetails", "temperatureTrendDetail", "trends",
                        "uvDetails", "visibilityDetails", "windDetails",
                    ]
                ),
                articles: placement.tables(1).map { article in
                    RichNewsArticle(
                        id: article.string(0),
                        locale: article.string(5),
                        headlineOverride: article.string(4),
                        supportedStorefronts: article.strings(1),
                        phenomena: article.strings(3),
                        alertIDs: article.tables(2).compactMap(uuid),
                        callToAction: article.table(6).map {
                            RichCallToAction(label: $0.string(0), url: $0.string(1))
                        }
                    )
                }
            )
        } ?? []
    }

    private func weatherChanges(_ changes: FlatBufferReader.Table) -> RichWeatherChanges {
        RichWeatherChanges(
            forecastStartsAt: date(changes.uint32(1)),
            forecastEndsAt: date(changes.uint32(2)),
            changes: changes.tables(3).map { change in
                RichTrendDeviation(
                    forecastStartsAt: date(change.uint32(0)),
                    forecastEndsAt: date(change.uint32(1)),
                    maxTemperatureChange: changeDirection(change.uint8(2)),
                    minTemperatureChange: changeDirection(change.uint8(3)),
                    daytimePrecipitationChange: changeDirection(change.uint8(4)),
                    nighttimePrecipitationChange: changeDirection(change.uint8(5))
                )
            }
        )
    }

    private func historicalComparisons(
        _ comparisons: FlatBufferReader.Table?
    ) -> [RichHistoricalComparison] {
        comparisons?.tables(1).map { comparison in
            RichHistoricalComparison(
                condition: coded(
                    comparison.uint8(0),
                    names: ["temperatureMin", "temperatureMax", "precipitation", "snow"]
                ),
                currentValue: double(comparison.float(1)),
                baselineValue: double(comparison.float(2)),
                deviation: coded(
                    comparison.uint8(3),
                    names: ["muchHigher", "higher", "normal", "lower", "muchLower"]
                ),
                baselineType: coded(comparison.uint8(4), names: ["mean"]),
                baselineStartsAt: nonzeroDate(comparison.uint32(5))
            )
        } ?? []
    }

    private func dataNotice(_ table: FlatBufferReader.Table) -> RichDataNotice {
        RichDataNotice(
            id: table.string(4),
            title: table.string(0),
            subtitle: table.string(1),
            symbolName: table.string(2),
            learnMoreURL: table.string(3)
        )
    }

    private func metadata(from table: FlatBufferReader.Table?) -> RichWeatherMetadata? {
        guard let metadata = table?.table(0) else { return nil }
        return RichWeatherMetadata(
            attributionURL: metadata.string(0),
            expiresAt: date(metadata.uint32(1)),
            language: metadata.string(2),
            latitude: double(metadata.float(3)),
            longitude: double(metadata.float(4)),
            providerLogo: metadata.string(5),
            providerName: metadata.string(6),
            readAt: date(metadata.uint32(7)),
            reportedAt: metadata.optionalUInt32(8).map(date),
            temporarilyUnavailable: metadata.bool(9),
            sourceType: coded(metadata.uint8(10), names: ["appleInternal", "modeled", "station"])
        )
    }

    private func uuid(_ table: FlatBufferReader.Table?) -> String? {
        guard let vector = table?.vector(0), vector.count == 16 else { return nil }
        let bytes = (0..<16).map { vector.start + $0 }.map {
            table?.reader.read(UInt8.self, at: $0) ?? 0
        }
        let hex = bytes.map { String(format: "%02x", $0) }.joined()
        return [8, 12, 16, 20].reversed().reduce(hex) { result, index in
            var result = result
            result.insert("-", at: result.index(result.startIndex, offsetBy: index))
            return result
        }
    }

    private func weatherCode(_ raw: UInt8, daylight: Bool) -> WeatherCode {
        let names = [
            "clear", "blizzard", "blowingDust", "blowingSnow", "breezy", "cloudy", "drizzle",
            "flurries", "foggy", "freezingDrizzle", "freezingRain", "frigid", "hail", "haze",
            "heavyRain", "heavySnow", "hot", "hurricane", "isolatedThunderstorms", "mostlyClear",
            "mostlyCloudy", "partlyCloudy", "rain", "scatteredThunderstorms", "sleet", "smoky",
            "snow", "strongStorms", "sunFlurries", "sunShowers", "thunderstorms", "tropicalStorm",
            "windy", "wintryMix",
        ]
        let condition = name(Int(raw), in: names)
        return WeatherCode(
            code: Int(raw),
            name: condition,
            artwork: WeatherArtwork(
                kind: "sfSymbol",
                name: symbolName(for: condition, daylight: daylight),
                renderingMode: "multicolor",
                emoji: emoji(for: condition, daylight: daylight)
            )
        )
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
        case "flurries", "snow", "heavySnow", "sunFlurries", "blizzard", "blowingSnow":
            "🌨️"
        case "isolatedThunderstorms", "scatteredThunderstorms", "strongStorms",
            "thunderstorms":
            "⛈️"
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
        case "partlyCloudy", "mostlyCloudy":
            daylight ? "cloud.sun.fill" : "cloud.moon.fill"
        case "cloudy": "cloud.fill"
        case "drizzle", "sunShowers":
            daylight ? "cloud.sun.rain.fill" : "cloud.moon.rain.fill"
        case "rain", "heavyRain": "cloud.rain.fill"
        case "freezingDrizzle", "freezingRain", "sleet", "wintryMix":
            "cloud.sleet.fill"
        case "flurries", "snow", "heavySnow", "sunFlurries": "cloud.snow.fill"
        case "blizzard", "blowingSnow": "wind.snow"
        case "isolatedThunderstorms", "scatteredThunderstorms", "strongStorms",
            "thunderstorms":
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

    private func precipitationType(_ raw: UInt8) -> CodedValue {
        coded(raw, names: ["clear", "rain", "snow", "sleet", "hail", "precipitation", "mixed"])
    }

    private func precipitationCondition(_ raw: UInt8) -> CodedValue {
        coded(
            raw,
            names: [
                "clear", "hail", "possibleHail", "sleet", "possibleSleet", "heavyRain",
                "rain", "drizzle", "possibleDrizzle", "heavySnow", "snow", "flurries",
                "possibleFlurries",
            ]
        )
    }

    private func precipitationRanges(
        _ ranges: [FlatBufferReader.Table]
    ) -> [RichPrecipitationRange] {
        ranges.map { range in
            RichPrecipitationRange(
                precipitationType: precipitationType(range.uint8(0)),
                expectedMillimeters: double(range.float(1)),
                expectedSnowMillimeters: double(range.float(4)),
                minimumSnowMillimeters: double(range.float(2)),
                maximumSnowMillimeters: double(range.float(3))
            )
        }
    }

    private func changeDirection(_ raw: UInt8) -> CodedValue {
        coded(raw, names: ["steady", "increase", "decrease"])
    }

    private func pollutantType(_ raw: UInt8) -> CodedValue {
        coded(
            raw,
            names: [
                "notAvailable", "c6h6", "nh3", "nmhc", "no", "no2", "nox", "ozone", "pm25",
                "so2", "pm10", "co", "trs",
            ]
        )
    }

    private func coded(_ raw: UInt8, names: [String]) -> CodedValue {
        CodedValue(code: Int(raw), name: name(Int(raw), in: names))
    }

    private func name(_ index: Int, in names: [String]) -> String {
        names.indices.contains(index) ? names[index] : "unknown"
    }

    private func percent(_ value: Int8) -> Int {
        value < 0 ? 0 : Int(value)
    }

    private func double(_ value: Float) -> Double {
        Double(value)
    }

    private func date(_ timestamp: UInt32) -> Date {
        Date(timeIntervalSince1970: TimeInterval(timestamp))
    }

    private func nonzeroDate(_ timestamp: UInt32) -> Date? {
        timestamp == 0 ? nil : date(timestamp)
    }

}
