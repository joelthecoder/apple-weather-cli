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
}
