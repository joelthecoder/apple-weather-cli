import CoreLocation
import Foundation
import WeatherKit

private struct ProbeResult: Encodable {
    let mode: String
    let elapsedMilliseconds: Double
    let encodedBytes: Int
    let observationDate: Date?
}

private struct SelectedWeather: Encodable {
    let current: CurrentWeather
    let hourly: Forecast<HourWeather>
    let daily: Forecast<DayWeather>
    let alerts: [WeatherAlert]?
}

private struct CompactWeather: Encodable {
    let current: CurrentWeather
    let today: Forecast<DayWeather>
    let alerts: [WeatherAlert]?
}

private func elapsedMilliseconds(since start: UInt64) -> Double {
    Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
}

let arguments = CommandLine.arguments.dropFirst()
guard
    arguments.count == 3,
    let latitude = Double(arguments[arguments.index(arguments.startIndex, offsetBy: 1)]),
    let longitude = Double(arguments[arguments.index(arguments.startIndex, offsetBy: 2)])
else {
    FileHandle.standardError.write(Data("Usage: weatherkit-probe MODE LATITUDE LONGITUDE\n".utf8))
    exit(64)
}

let mode = String(arguments[arguments.startIndex])
let location = CLLocation(latitude: latitude, longitude: longitude)
let completion = DispatchSemaphore(value: 0)

Task {
    defer { completion.signal() }
    do {
        let start = DispatchTime.now().uptimeNanoseconds
        let data: Data
        let observationDate: Date?

        switch mode {
        case "current":
            let value = try await WeatherService.shared.weather(for: location, including: .current)
            data = try JSONEncoder().encode(value)
            observationDate = value.date
        case "selected":
            let (current, hourly, daily, alerts) = try await WeatherService.shared.weather(
                for: location,
                including: .current, .hourly, .daily, .alerts
            )
            data = try JSONEncoder().encode(
                SelectedWeather(current: current, hourly: hourly, daily: daily, alerts: alerts)
            )
            observationDate = current.date
        case "compact":
            let now = Date()
            let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now)!
            let (current, today, alerts) = try await WeatherService.shared.weather(
                for: location,
                including: .current, .daily(startDate: now, endDate: tomorrow), .alerts
            )
            data = try JSONEncoder().encode(
                CompactWeather(current: current, today: today, alerts: alerts)
            )
            observationDate = current.date
        case "aggregate":
            let value = try await WeatherService.shared.weather(for: location)
            data = try JSONEncoder().encode(value)
            observationDate = value.currentWeather.date
        case "history":
            let value = try await WeatherService.shared.weather(
                for: location,
                including: .historicalComparisons
            )
            data = try JSONEncoder().encode(value)
            observationDate = value?.metadata.date
        default:
            throw NSError(
                domain: "weatherkit-probe",
                code: 64,
                userInfo: [NSLocalizedDescriptionKey: "Unknown probe mode: \(mode)"]
            )
        }

        let result = ProbeResult(
            mode: mode,
            elapsedMilliseconds: elapsedMilliseconds(since: start),
            encodedBytes: data.count,
            observationDate: observationDate
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        FileHandle.standardOutput.write(try encoder.encode(result))
        FileHandle.standardOutput.write(Data("\n".utf8))
    } catch {
        FileHandle.standardError.write(Data("\(error)\n".utf8))
        exit(1)
    }
}

while completion.wait(timeout: .now() + 0.05) == .timedOut {
    RunLoop.current.run(until: Date().addingTimeInterval(0.05))
}
