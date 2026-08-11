import CoreLocation
import Foundation
import WeatherKit

private struct Sample: Encodable {
    let request: Int
    let elapsedMilliseconds: Double
    let observationDate: Date
}

guard CommandLine.arguments.count == 4,
    let latitude = Double(CommandLine.arguments[1]),
    let longitude = Double(CommandLine.arguments[2]),
    let repetitions = Int(CommandLine.arguments[3]),
    repetitions > 0
else {
    FileHandle.standardError.write(
        Data("Usage: weatherkit-resident-probe LATITUDE LONGITUDE REPETITIONS\n".utf8))
    exit(64)
}

let location = CLLocation(latitude: latitude, longitude: longitude)
let completion = DispatchSemaphore(value: 0)

Task {
    defer { completion.signal() }
    do {
        var samples: [Sample] = []
        for request in 1...repetitions {
            let start = DispatchTime.now().uptimeNanoseconds
            let current = try await WeatherService.shared.weather(for: location, including: .current)
            samples.append(
                Sample(
                    request: request,
                    elapsedMilliseconds: Double(
                        DispatchTime.now().uptimeNanoseconds - start) / 1_000_000,
                    observationDate: current.date
                ))
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        FileHandle.standardOutput.write(try encoder.encode(samples))
        FileHandle.standardOutput.write(Data("\n".utf8))
    } catch {
        FileHandle.standardError.write(Data("\(error)\n".utf8))
        exit(1)
    }
}

while completion.wait(timeout: .now() + 0.05) == .timedOut {
    RunLoop.current.run(until: Date().addingTimeInterval(0.05))
}
