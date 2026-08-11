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
        let metadata = metadata(from: root.table(1) ?? root.table(0))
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
            fetchedAt: metadata?.readTime,
            expiresAt: metadata?.expireTime,
            current: root.table(1).map(current),
            airQuality: root.table(0).map(airQuality),
            alerts: alerts(root.table(6)),
            hourly: hourly(root.table(3)),
            daily: daily(root.table(2)),
            nextHour: nextHour(root.table(4)),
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
            snowfallAmountNext24HoursMillimeters: double(table.float(30))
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
                areaName: alert.string(2),
                area: alert.string(22),
                description: alert.string(5),
                phenomenon: alert.string(13),
                source: alert.string(16),
                eventSource: alert.string(17),
                countryCode: alert.string(4),
                detailsURL: alert.string(12),
                attributionURL: alert.string(3),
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
                messages: alert.tables(23).map {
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
                uvIndex: Int(hour.uint8(21)),
                visibilityMeters: double(hour.float(22)),
                pressureMillibars: double(hour.float(13)),
                windDirectionDegrees: Int(hour.uint16(23)),
                windSpeedMetersPerSecond: double(hour.float(25)),
                windGustMetersPerSecond: double(hour.float(24)),
                precipitationChancePercent: percent(hour.int8(11)),
                precipitationType: precipitationType(hour.uint8(12)),
                precipitationAmountMillimeters: double(hour.float(9)),
                precipitationIntensityMillimetersPerHour: double(hour.float(10)),
                snowfallAmountMillimeters: double(hour.float(16))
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
                snowfallAmountMillimeters: double(day.float(13)),
                uvIndexMax: Int(day.uint8(5)),
                windSpeedAverageMetersPerSecond: double(day.float(29)),
                windSpeedMaxMetersPerSecond: double(day.float(30)),
                windGustMaxMetersPerSecond: double(day.float(28)),
                visibilityMinMeters: double(day.float(32)),
                visibilityMaxMeters: double(day.float(31)),
                sunrise: day.optionalUInt32(16).map(date),
                sunset: day.optionalUInt32(20).map(date),
                moonrise: day.optionalUInt32(7).map(date),
                moonset: day.optionalUInt32(8).map(date),
                moonPhase: coded(
                    day.uint8(6),
                    names: [
                        "new", "waxingCrescent", "firstQuarter", "waxingGibbous", "full",
                        "waningGibbous", "thirdQuarter", "waningCrescent",
                    ]
                )
            )
        } ?? []
    }

    private func nextHour(_ forecast: FlatBufferReader.Table?) -> [RichMinuteForecast] {
        forecast?.tables(5).map { minute in
            RichMinuteForecast(
                startsAt: date(minute.uint32(0)),
                precipitationChancePercent: percent(minute.int8(1)),
                precipitationIntensityMillimetersPerHour: double(minute.float(2))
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

    private func metadata(from table: FlatBufferReader.Table?) -> Metadata? {
        guard let metadata = table?.table(0) else { return nil }
        return Metadata(
            readTime: date(metadata.uint32(7)),
            expireTime: date(metadata.uint32(1))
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

    private struct Metadata {
        let readTime: Date
        let expireTime: Date
    }
}
