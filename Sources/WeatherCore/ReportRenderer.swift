import Foundation

public struct ReportRenderer: Sendable {
    private enum ANSI {
        static let bold = "\u{001B}[1m"
        static let cyan = "\u{001B}[36m"
        static let dim = "\u{001B}[2m"
        static let reset = "\u{001B}[0m"
    }

    public init() {}

    public func render(_ report: WeatherReport, color: Bool) -> String {
        let style: (String, String) -> String = { code, value in
            color ? "\(code)\(value)\(ANSI.reset)" : value
        }

        var lines = [
            style(ANSI.bold, report.location),
            "\(symbol(for: report.condition)) \(style(ANSI.cyan, report.condition))  \(report.temperature)",
        ]

        var temperatureDetails: [String] = []
        append("Feels \(report.feelsLike)", value: report.feelsLike, to: &temperatureDetails)
        append("H \(report.high)", value: report.high, to: &temperatureDetails)
        append("L \(report.low)", value: report.low, to: &temperatureDetails)
        if !temperatureDetails.isEmpty {
            lines.append(style(ANSI.dim, temperatureDetails.joined(separator: "  ")))
        }

        var details: [String] = []
        append(
            "Rain \(report.precipitationChance)", value: report.precipitationChance, to: &details)
        append("Wind \(report.windSpeed)", value: report.windSpeed, to: &details)
        append("Humidity \(report.humidity)", value: report.humidity, to: &details)
        append("UV \(report.uvIndex)", value: report.uvIndex, to: &details)
        if !details.isEmpty {
            lines.append(details.joined(separator: "  •  "))
        }

        return lines.joined(separator: "\n")
    }

    private func append(_ label: String, value: String, to values: inout [String]) {
        if !value.isEmpty { values.append(label) }
    }

    private func symbol(for condition: String) -> String {
        let normalized = condition.lowercased()
        if normalized.contains("thunder") { return "⛈" }
        if normalized.contains("snow") || normalized.contains("flurr") { return "❄︎" }
        if normalized.contains("rain") || normalized.contains("drizzle") { return "☂" }
        if normalized.contains("fog") || normalized.contains("haze") { return "≋" }
        if normalized.contains("cloud") || normalized.contains("overcast") { return "☁︎" }
        if normalized.contains("clear") || normalized.contains("sun") { return "☀︎" }
        return "◌"
    }
}
