import Foundation

public enum WeatherUnitSystem: String, Codable, Sendable {
    case metric
    case imperial
}

public struct WeatherUnitFormatter: Sendable {
    public let units: WeatherUnitSystem

    public init(units: WeatherUnitSystem) {
        self.units = units
    }

    public func temperature(celsius: Double) -> String {
        let value = units == .metric ? celsius : ((celsius * 9 / 5) + 32)
        let suffix = units == .metric ? "°C" : "°F"
        return "\(Int(value.rounded()))\(suffix)"
    }

    public func windSpeed(metersPerSecond: Double) -> String {
        let value = metersPerSecond * (units == .metric ? 3.6 : 2.236_936_292_054_4)
        let suffix = units == .metric ? "km/h" : "mph"
        return "\(Int(value.rounded())) \(suffix)"
    }
}
