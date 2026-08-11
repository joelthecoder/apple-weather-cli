import Testing

@testable import WeatherCore

@Suite("Terminal rendering")
struct ReportRendererTests {
    private let report = WeatherReport(
        location: "Rainford",
        condition: "Light Rain",
        temperature: "12°C",
        feelsLike: "10°C",
        high: "14°C",
        low: "7°C",
        humidity: "63%",
        precipitationChance: "80%",
        windSpeed: "18 km/h",
        uvIndex: "2"
    )

    @Test("Plain output is readable and complete")
    func plainOutput() {
        let output = ReportRenderer().render(report, color: false)

        #expect(output.hasPrefix("Rainford\n☂ Light Rain  12°C"))
        #expect(output.contains("H 14°C"))
        #expect(output.contains("Rain 80%"))
        #expect(!output.contains("\u{001B}["))
    }

    @Test("Color output resets ANSI styles")
    func colorOutput() {
        let output = ReportRenderer().render(report, color: true)
        #expect(output.contains("\u{001B}[1mRainford\u{001B}[0m"))
    }

    @Test("Missing optional details do not leave labels behind")
    func omitsMissingDetails() {
        let minimal = WeatherReport(
            location: "Sunmere",
            condition: "Clear",
            temperature: "22°C",
            feelsLike: "",
            high: "",
            low: "",
            humidity: "",
            precipitationChance: "",
            windSpeed: "",
            uvIndex: ""
        )
        let output = ReportRenderer().render(minimal, color: false)
        #expect(output.split(separator: "\n").count == 2)
    }
}
