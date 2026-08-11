import Foundation
import Testing

@testable import WeatherCore

@Suite("Weather display units")
struct WeatherUnitsTests {
    @Test("Formats metric temperatures and wind")
    func metric() {
        let formatter = WeatherUnitFormatter(units: .metric)

        #expect(formatter.temperature(celsius: 20) == "20°C")
        #expect(formatter.windSpeed(metersPerSecond: 10) == "36 km/h")
    }

    @Test("Formats imperial temperatures and wind")
    func imperial() {
        let formatter = WeatherUnitFormatter(units: .imperial)

        #expect(formatter.temperature(celsius: 20) == "68°F")
        #expect(formatter.windSpeed(metersPerSecond: 10) == "22 mph")
    }

    @Test("Automatic units follow US, metric, and UK locale conventions")
    func automatic() {
        let us = WeatherUnitFormatter(units: .auto, locale: Locale(identifier: "en_US"))
        let canada = WeatherUnitFormatter(units: .auto, locale: Locale(identifier: "en_CA"))
        let uk = WeatherUnitFormatter(units: .auto, locale: Locale(identifier: "en_GB"))

        #expect(us.temperature(celsius: 20) == "68°F")
        #expect(us.windSpeed(metersPerSecond: 10) == "22 mph")
        #expect(canada.temperature(celsius: 20) == "20°C")
        #expect(canada.windSpeed(metersPerSecond: 10) == "36 km/h")
        #expect(uk.temperature(celsius: 20) == "20°C")
        #expect(uk.windSpeed(metersPerSecond: 10) == "22 mph")
    }
}
