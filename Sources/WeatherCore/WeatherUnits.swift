import Foundation

public enum WeatherUnitSystem: String, Codable, Sendable {
    case auto
    case metric
    case imperial
}

public struct WeatherUnitFormatter: Sendable {
    public let units: WeatherUnitSystem
    public let locale: Locale

    public init(units: WeatherUnitSystem, locale: Locale = .autoupdatingCurrent) {
        self.units = units
        self.locale = locale
    }

    public func temperature(celsius: Double) -> String {
        let value = usesFahrenheit ? ((celsius * 9 / 5) + 32) : celsius
        let suffix = usesFahrenheit ? "°F" : "°C"
        return "\(Int(value.rounded()))\(suffix)"
    }

    public func windSpeed(metersPerSecond: Double) -> String {
        let value = metersPerSecond * (usesMilesPerHour ? 2.236_936_292_054_4 : 3.6)
        let suffix = usesMilesPerHour ? "mph" : "km/h"
        return "\(Int(value.rounded())) \(suffix)"
    }

    private var usesFahrenheit: Bool {
        switch units {
        case .auto: locale.measurementSystem == .us
        case .metric: false
        case .imperial: true
        }
    }

    private var usesMilesPerHour: Bool {
        switch units {
        case .auto: locale.measurementSystem != .metric
        case .metric: false
        case .imperial: true
        }
    }
}
