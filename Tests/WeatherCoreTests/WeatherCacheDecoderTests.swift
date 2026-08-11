import Foundation
import Testing

@testable import WeatherCore

@Suite("Weather cache decoding")
struct WeatherCacheDecoderTests {
    @Test("Decodes condition artwork from a WeatherKit v2 FlatBuffer")
    func decodesMinimalCurrentWeather() throws {
        let report = try WeatherCacheDecoder().decode(
            minimalWeather(),
            latitude: 46.12,
            longitude: -80.57,
            timeZone: "America/Toronto",
            fallbackName: "Sunmere"
        )

        #expect(report.location.name == "Sunmere")
        #expect(report.current?.condition.name == "thunderstorms")
        #expect(report.current?.condition.artwork.name == "cloud.bolt.rain.fill")
        #expect(report.current?.condition.artwork.emoji == "⛈️")
        #expect(report.current?.daylight == true)
    }

    @Test("Decodes every cached WeatherKit v2 dataset")
    func decodesCompleteWeather() throws {
        let report = try WeatherCacheDecoder().decode(
            completeWeather(),
            latitude: 46.12,
            longitude: -80.57,
            timeZone: "America/Toronto",
            fallbackName: "Fallback"
        )

        #expect(report.location.name == "Sunmere")
        #expect(report.location.secondaryName == "Ontario")
        #expect(report.datasetMetadata.currentWeather?.providerName == "Apple Weather")
        #expect(report.datasetMetadata.currentWeather?.sourceType.name == "modeled")
        #expect(report.current?.perceivedPrecipitationIntensityMillimetersPerHour == 1.25)
        #expect(report.current?.precipitationByTypeNextHour.first?.precipitationType.name == "rain")
        #expect(report.current?.precipitationByTypeNextHour.first?.expectedSnowMillimeters == 4)
        #expect(report.airQuality?.index == 42)
        #expect(report.airQuality?.pollutants.first?.pollutant.name == "ozone")

        let alert = try #require(report.alerts.first)
        #expect(report.alertDetailsURL == "https://example.com/alerts")
        #expect(alert.eventToken == "THUNDERSTORM_WARNING")
        #expect(alert.responses.map(\.name) == ["shelter", "monitor"])
        #expect(alert.area == "Sunmere metro")
        #expect(alert.eventTexts.first?.message == "Take shelter.")

        let hour = try #require(report.hourly.first)
        #expect(hour.cloudCoverLowAltitudePercent == 22)
        #expect(hour.pressureTrend.name == "steady")
        #expect(hour.snowfallIntensityMillimetersPerHour == 0.75)
        #expect(hour.snowfallAmountMillimeters == 1.5)

        let day = try #require(report.daily.first)
        #expect(day.sunriseCivil == Date(timeIntervalSince1970: 1_700_000_170))
        #expect(day.temperatureMaxAt == Date(timeIntervalSince1970: 1_700_000_250))
        #expect(day.precipitationByType.first?.minimumSnowMillimeters == 2)
        #expect(day.daytime?.windDirectionDegrees == 275)
        #expect(day.daytime?.uvIndexMax == 7)
        #expect(day.daytime?.temperatureApparentMaxCelsius == 24)

        let nextHour = try #require(report.nextHour)
        #expect(nextHour.startsAt == Date(timeIntervalSince1970: 1_700_000_300))
        #expect(nextHour.conditions.first?.forecastToken.name == "startStop")
        #expect(nextHour.conditions.first?.parameters.first?.type.name == "secondAt")
        #expect(nextHour.summaries.first?.condition.name == "rain")
        #expect(nextHour.minutes.first?.perceivedPrecipitationIntensityMillimetersPerHour == 2.5)

        let news = try #require(report.news.first)
        #expect(news.priority == 9)
        #expect(news.placement.name == "severeWeather")
        #expect(news.articles.first?.supportedStorefronts == ["CAN", "USA"])
        #expect(news.articles.first?.alertIDs == ["00010203-0405-0607-0809-0a0b0c0d0e0f"])
        #expect(news.articles.first?.callToAction?.label == "Read more")

        #expect(report.weatherChanges?.changes.first?.maxTemperatureChange.name == "decrease")
        #expect(report.historicalComparisons.first?.condition.name == "temperatureMax")
        #expect(report.historicalComparisons.first?.deviation.name == "lower")
        #expect(report.dataNotice?.id == "notice-1")
    }

    @Test("Provides a portable emoji for every decoded condition")
    func conditionEmoji() throws {
        let expected = [
            "☀️", "🌨️", "💨", "🌨️", "💨", "☁️", "🌦️", "🌨️", "🌫️", "❄️",
            "❄️", "🥶", "🌨️", "🌫️", "🌧️", "🌨️", "🥵", "🌀", "⛈️", "🌤️",
            "🌤️", "🌤️", "🌧️", "⛈️", "❄️", "🌫️", "🌨️", "⛈️", "🌨️", "🌦️",
            "⛈️", "🌀", "💨", "❄️",
        ]

        for (rawCondition, emoji) in expected.enumerated() {
            let report = try WeatherCacheDecoder().decode(
                minimalWeather(condition: UInt8(rawCondition)),
                latitude: 46.12,
                longitude: -80.57,
                timeZone: "America/Toronto",
                fallbackName: "Sunmere"
            )
            #expect(report.current?.condition.artwork.emoji == emoji)
        }

        let nightExpected: [(condition: UInt8, emoji: String)] = [
            (0, "🌙"), (6, "🌦️"), (16, "🥵"), (19, "🌙"), (20, "☁️"), (21, "☁️"),
            (29, "🌦️"),
        ]
        for expected in nightExpected {
            let report = try WeatherCacheDecoder().decode(
                minimalWeather(condition: expected.condition, daylight: false),
                latitude: 46.12,
                longitude: -80.57,
                timeZone: "America/Toronto",
                fallbackName: "Sunmere"
            )
            #expect(report.current?.condition.artwork.emoji == expected.emoji)
        }

        let unknown = try WeatherCacheDecoder().decode(
            minimalWeather(condition: 255),
            latitude: 46.12,
            longitude: -80.57,
            timeZone: "America/Toronto",
            fallbackName: "Sunmere"
        )
        #expect(unknown.current?.condition.name == "unknown")
        #expect(unknown.current?.condition.artwork.emoji == "🌡️")
    }

    @Test("Precise location marks and enriches the nearest cached place")
    func enrichesNearestLocation() {
        let places = [
            place(name: "Sunmere", latitude: 46.12, longitude: -80.57),
            place(name: "Vancouver", latitude: 49.28, longitude: -123.12),
        ]
        let precise = PreciseLocation(
            latitude: 46.121,
            longitude: -80.571,
            altitudeMeters: 1_045,
            horizontalAccuracyMeters: 12,
            measuredAt: .now,
            formattedAddress: "16 Example St, Sunmere, ON",
            street: "16 Example St",
            city: "Sunmere",
            region: "ON",
            postalCode: nil,
            country: "Canada",
            countryCode: "CA"
        )

        let enriched = RichWeatherDocument(locations: places).includingPreciseLocation(precise)
        let privateSelection = RichWeatherDocument(locations: places).includingPreciseLocation(
            precise,
            includeAddress: false
        )

        #expect(enriched.locations[0].location.isCurrentLocation == true)
        #expect(enriched.locations[0].location.formattedAddress == precise.formattedAddress)
        #expect(enriched.locations[0].location.street == precise.street)
        #expect(enriched.locations[0].location.city == precise.city)
        #expect(enriched.locations[0].location.region == precise.region)
        #expect(enriched.locations[0].location.country == precise.country)
        #expect(enriched.locations[0].location.latitude == precise.latitude)
        #expect(enriched.locations[0].location.longitude == precise.longitude)
        #expect(enriched.locations[1].location.isCurrentLocation == false)
        #expect(privateSelection.locations[0].location.isCurrentLocation == true)
        #expect(privateSelection.locations[0].location.formattedAddress == nil)
    }

    private func place(name: String, latitude: Double, longitude: Double) -> RichLocationWeather {
        RichLocationWeather(
            location: RichLocation(
                name: name,
                secondaryName: nil,
                formattedAddress: nil,
                countryCode: nil,
                timeZone: nil,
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

    private func minimalWeather(condition: UInt8 = 30, daylight: Bool = true) -> Data {
        var data = Data(repeating: 0, count: 54)
        write(UInt32(12), at: 0, to: &data)

        write(UInt16(8), at: 4, to: &data)
        write(UInt16(8), at: 6, to: &data)
        write(UInt16(0), at: 8, to: &data)
        write(UInt16(4), at: 10, to: &data)
        write(Int32(8), at: 12, to: &data)
        write(UInt32(28), at: 16, to: &data)

        write(UInt16(20), at: 24, to: &data)
        write(UInt16(10), at: 26, to: &data)
        write(UInt16(0), at: 28, to: &data)
        write(UInt16(4), at: 30, to: &data)
        write(UInt16(0), at: 32, to: &data)
        write(UInt16(0), at: 34, to: &data)
        write(UInt16(0), at: 36, to: &data)
        write(UInt16(0), at: 38, to: &data)
        write(UInt16(8), at: 40, to: &data)
        write(UInt16(9), at: 42, to: &data)
        write(Int32(20), at: 44, to: &data)
        write(UInt32(1_786_468_800), at: 48, to: &data)
        write(condition, at: 52, to: &data)
        write(UInt8(daylight ? 1 : 0), at: 53, to: &data)
        return data
    }

    private func completeWeather() -> Data {
        typealias V = FlatBufferFixtureValue
        let metadata: [Int: V] = [
            0: .string("https://example.com/attribution"),
            1: .uint32(1_700_003_600),
            2: .string("en-CA"),
            3: .float(46.12),
            4: .float(-80.57),
            5: .string("https://example.com/logo.svg"),
            6: .string("Apple Weather"),
            7: .uint32(1_700_000_000),
            8: .uint32(1_699_999_900),
            9: .uint8(1),
            10: .uint8(1),
        ]
        let precipitationRange: [Int: V] = [
            0: .uint8(1), 1: .float(8), 2: .float(2), 3: .float(3), 4: .float(4),
        ]
        let dayPart: [Int: V] = [
            0: .uint32(1_700_000_100), 1: .uint32(1_700_001_000),
            2: .int8(60), 3: .int8(20), 4: .int8(30), 5: .int8(40),
            6: .uint8(21), 7: .int8(55), 8: .int8(70), 9: .int8(40),
            10: .float(8), 11: .tables([precipitationRange]), 12: .int8(80),
            13: .uint8(1), 14: .float(4), 15: .float(22), 16: .float(10),
            17: .float(20_000), 18: .float(5_000), 19: .uint16(275),
            20: .float(14), 21: .float(5), 22: .float(9), 23: .float(2),
            24: .float(2.25), 25: .uint8(1), 26: .uint8(7), 27: .float(9),
            28: .float(24), 29: .uint8(1),
        ]
        let day: [Int: V] = [
            0: .uint32(1_700_000_000), 1: .uint32(1_700_086_400), 2: .uint8(21),
            3: .int8(80), 4: .int8(35), 5: .uint8(7), 6: .uint8(4),
            7: .uint32(1_700_000_070), 8: .uint32(1_700_000_080), 9: .float(8),
            10: .tables([precipitationRange]), 11: .int8(80), 12: .uint8(1),
            13: .float(4), 14: .uint32(1_700_000_140), 15: .uint32(1_700_000_150),
            16: .uint32(1_700_000_160), 17: .uint32(1_700_000_170),
            18: .uint32(1_700_000_180), 19: .uint32(1_700_000_190),
            20: .uint32(1_700_000_200), 21: .uint32(1_700_000_210),
            22: .uint32(1_700_000_220), 23: .uint32(1_700_000_230),
            24: .float(23), 25: .uint32(1_700_000_250), 26: .float(9),
            27: .uint32(1_700_000_270), 28: .float(15), 29: .float(5),
            30: .float(10), 31: .float(20_000), 32: .float(5_000),
            33: .table(dayPart), 34: .table(dayPart), 35: .table(dayPart),
        ]
        let hour: [Int: V] = [
            0: .uint32(1_700_000_000), 1: .int8(50), 2: .int8(22), 3: .int8(33),
            4: .int8(44), 5: .uint8(30), 6: .uint8(1), 7: .int8(60),
            8: .float(1.25), 9: .float(2), 10: .float(2.5), 11: .int8(70),
            12: .uint8(1), 13: .float(1_010), 14: .uint8(2), 15: .float(0.75),
            16: .float(1.5), 17: .float(18), 18: .float(17), 20: .float(10),
            21: .uint8(5), 22: .float(15_000), 23: .uint16(180), 24: .float(12),
            25: .float(8),
        ]
        let current: [Int: V] = [
            0: .table(metadata), 1: .uint32(1_700_000_000), 2: .int8(50),
            3: .int8(22), 4: .int8(33), 5: .int8(44), 6: .uint8(30),
            7: .uint8(1), 8: .int8(60), 9: .float(1.25), 10: .float(1),
            11: .float(2), 12: .float(3), 13: .float(4), 14: .float(5),
            15: .float(6), 16: .tables([precipitationRange]),
            17: .tables([precipitationRange]), 18: .tables([precipitationRange]),
            19: .tables([precipitationRange]), 20: .tables([precipitationRange]),
            21: .tables([precipitationRange]), 22: .float(2.5), 23: .float(1_010),
            24: .uint8(2), 25: .float(1), 26: .float(2), 27: .float(3),
            28: .float(4), 29: .float(5), 30: .float(6), 31: .float(18),
            32: .float(17), 34: .float(10), 35: .uint8(5), 36: .float(15_000),
            37: .uint16(180), 38: .float(12), 39: .float(8),
        ]
        let airQuality: [Int: V] = [
            0: .table(metadata), 1: .uint8(2), 2: .uint16(42), 3: .uint8(1),
            4: .tables([[0: .uint8(7), 1: .float(12.5), 2: .uint8(1)]]),
            5: .uint8(4), 6: .uint8(7), 7: .string("CAQI"),
        ]
        let uuid: [Int: V] = [0: .bytes(Array(0...15))]
        let alert: [Int: V] = [
            0: .table(uuid), 1: .string("area-1"), 2: .string("Sunmere"),
            3: .string("https://example.com/source"), 4: .string("CA"),
            5: .string("Thunderstorm warning"), 6: .string("THUNDERSTORM_WARNING"),
            7: .uint32(1_700_000_000), 8: .uint32(1_700_003_600),
            9: .uint32(1_699_999_900), 10: .uint32(1_700_000_100),
            11: .uint32(1_700_003_500), 12: .string("https://example.com/alert/1"),
            13: .string("Thunderstorm"), 14: .uint8(2), 15: .uint8(11),
            16: .string("Environment Canada"), 17: .string("CA"), 18: .uint8(1),
            19: .uint8(2), 20: .uint8(2), 21: .bytes([1, 6]),
            22: .string("Sunmere metro"),
            23: .tables([[0: .string("en"), 1: .string("Take shelter.")]]),
        ]
        let condition: [Int: V] = [
            0: .uint32(1_700_000_300), 1: .uint32(1_700_000_600), 2: .uint8(3),
            3: .uint8(6), 4: .uint8(0),
            5: .tables([[0: .uint8(1), 1: .uint32(1_700_000_450)]]),
        ]
        let article: [Int: V] = [
            0: .string("article-1"), 1: .strings(["CAN", "USA"]),
            2: .tables([uuid]), 3: .strings(["Thunderstorm"]),
            4: .string("Storm safety"), 5: .string("en-CA"),
            6: .table([0: .string("Read more"), 1: .string("https://example.com/news")]),
        ]

        return FlatBufferFixtureBuilder.build(root: [
            0: .table(airQuality),
            1: .table(current),
            2: .table([0: .table(metadata), 1: .tables([day])]),
            3: .table([0: .table(metadata), 1: .tables([hour])]),
            4: .table([
                0: .table(metadata), 1: .tables([condition]),
                2: .tables([
                    [
                        0: .uint32(1_700_000_300), 1: .uint32(1_700_000_600),
                        2: .uint8(1), 3: .int8(75), 4: .float(2),
                    ]
                ]),
                3: .uint32(1_700_000_300), 4: .uint32(1_700_003_900),
                5: .tables([
                    [
                        0: .uint32(1_700_000_300), 1: .int8(75), 2: .float(2), 3: .float(2.5),
                    ]
                ]),
            ]),
            5: .table([
                0: .table(metadata),
                1: .tables([
                    [
                        0: .uint8(9), 1: .tables([article]), 2: .uint8(6),
                    ]
                ]),
            ]),
            6: .table([
                0: .table(metadata), 1: .string("https://example.com/alerts"),
                2: .tables([alert]),
            ]),
            7: .table([
                0: .table(metadata), 1: .uint32(1_700_086_400),
                2: .uint32(1_700_172_800),
                3: .tables([
                    [
                        0: .uint32(1_700_086_400), 1: .uint32(1_700_172_800),
                        2: .uint8(2), 3: .uint8(1), 4: .uint8(0), 5: .uint8(2),
                    ]
                ]),
            ]),
            8: .table([
                0: .table(metadata),
                1: .tables([
                    [
                        0: .uint8(1), 1: .float(20), 2: .float(25), 3: .uint8(3),
                        4: .uint8(0), 5: .uint32(1_600_000_000),
                    ]
                ]),
            ]),
            9: .table([
                0: .table(metadata), 1: .string("Sunmere precise"), 2: .string("CA"),
                3: .string("America/Toronto"), 4: .string("Sunmere"),
                5: .string("Ontario"),
            ]),
            13: .table([
                0: .string("Data notice"), 1: .string("Terms apply"),
                2: .string("info.circle"), 3: .string("https://example.com/notice"),
                4: .string("notice-1"),
            ]),
        ])
    }

    private func write<T: FixedWidthInteger>(_ value: T, at offset: Int, to data: inout Data) {
        withUnsafeBytes(of: value.littleEndian) { bytes in
            data.replaceSubrange(offset..<(offset + bytes.count), with: bytes)
        }
    }
}
