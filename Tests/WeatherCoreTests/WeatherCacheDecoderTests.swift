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

        #expect(enriched.locations[0].location.isCurrentLocation == true)
        #expect(enriched.locations[0].location.formattedAddress == precise.formattedAddress)
        #expect(enriched.locations[1].location.isCurrentLocation == false)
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
            nextHour: [],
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

    private func write<T: FixedWidthInteger>(_ value: T, at offset: Int, to data: inout Data) {
        withUnsafeBytes(of: value.littleEndian) { bytes in
            data.replaceSubrange(offset..<(offset + bytes.count), with: bytes)
        }
    }
}
