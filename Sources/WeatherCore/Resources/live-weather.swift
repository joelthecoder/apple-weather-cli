import CoreLocation
import Foundation
import WeatherKit

private struct LiveWeatherEnvelope: Codable {
    let latitude: Double
    let longitude: Double
    let weather: Weather
    let historicalComparisons: HistoricalComparisons?
}

private struct LiveWeatherResponse: Codable {
    let attribution: LiveWeatherAttribution
    let locations: [LiveWeatherEnvelope]
}

private struct LiveWeatherAttribution: Codable {
    let serviceName: String
    let legalPageURL: String
    let combinedMarkLightURL: String
    let combinedMarkDarkURL: String
    let squareMarkURL: String

    init(_ attribution: WeatherAttribution) {
        serviceName = attribution.serviceName
        legalPageURL = attribution.legalPageURL.absoluteString
        combinedMarkLightURL = attribution.combinedMarkLightURL.absoluteString
        combinedMarkDarkURL = attribution.combinedMarkDarkURL.absoluteString
        squareMarkURL = attribution.squareMarkURL.absoluteString
    }
}

let values = CommandLine.arguments.dropFirst().compactMap(Double.init)
guard !values.isEmpty, values.count.isMultiple(of: 2) else {
    FileHandle.standardError.write(Data("Expected one or more latitude/longitude pairs.\n".utf8))
    exit(64)
}
let coordinates = stride(from: 0, to: values.count, by: 2).map {
    (latitude: values[$0], longitude: values[$0 + 1])
}
guard
    coordinates.allSatisfy({
        (-90...90).contains($0.latitude) && (-180...180).contains($0.longitude)
    })
else {
    FileHandle.standardError.write(Data("A coordinate is outside the valid range.\n".utf8))
    exit(64)
}

let completion = DispatchSemaphore(value: 0)
Task {
    defer { completion.signal() }
    do {
        async let attribution = WeatherService.shared.attribution
        let result = try await withThrowingTaskGroup(
            of: (Int, LiveWeatherEnvelope).self,
            returning: [LiveWeatherEnvelope].self
        ) { group in
            for (index, coordinate) in coordinates.enumerated() {
                group.addTask {
                    let location = CLLocation(
                        latitude: coordinate.latitude,
                        longitude: coordinate.longitude
                    )
                    async let weather = WeatherService.shared.weather(for: location)
                    async let historicalComparisons = WeatherService.shared.weather(
                        for: location,
                        including: .historicalComparisons
                    )
                    return try await (
                        index,
                        LiveWeatherEnvelope(
                            latitude: coordinate.latitude,
                            longitude: coordinate.longitude,
                            weather: weather,
                            historicalComparisons: historicalComparisons
                        )
                    )
                }
            }
            var ordered = [LiveWeatherEnvelope?](repeating: nil, count: coordinates.count)
            for try await (index, value) in group { ordered[index] = value }
            return ordered.compactMap { $0 }
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let response = LiveWeatherResponse(
            attribution: LiveWeatherAttribution(try await attribution),
            locations: result
        )
        FileHandle.standardOutput.write(try encoder.encode(response))
    } catch {
        FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
        exit(1)
    }
}

while completion.wait(timeout: .now() + 0.05) == .timedOut {
    RunLoop.current.run(until: Date().addingTimeInterval(0.05))
}
