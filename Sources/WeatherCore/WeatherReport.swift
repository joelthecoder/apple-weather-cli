public struct WeatherReport: Codable, Equatable, Sendable {
    public let schema: Int
    public let source: String
    public let location: String
    public let condition: String
    public let temperature: String
    public let feelsLike: String
    public let high: String
    public let low: String
    public let humidity: String
    public let precipitationChance: String
    public let windSpeed: String
    public let uvIndex: String

    public init(
        schema: Int = 1,
        source: String = "Apple Weather",
        location: String,
        condition: String,
        temperature: String,
        feelsLike: String,
        high: String,
        low: String,
        humidity: String,
        precipitationChance: String,
        windSpeed: String,
        uvIndex: String
    ) {
        self.schema = schema
        self.source = source
        self.location = location
        self.condition = condition
        self.temperature = temperature
        self.feelsLike = feelsLike
        self.high = high
        self.low = low
        self.humidity = humidity
        self.precipitationChance = precipitationChance
        self.windSpeed = windSpeed
        self.uvIndex = uvIndex
    }
}
