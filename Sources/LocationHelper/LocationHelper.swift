@preconcurrency import CoreLocation
import Foundation

@main
struct LocationHelper {
    static func main() async {
        guard
            let outputIndex = CommandLine.arguments.firstIndex(of: "--output"),
            CommandLine.arguments.indices.contains(outputIndex + 1)
        else { return }

        let outputURL = URL(fileURLWithPath: CommandLine.arguments[outputIndex + 1])
        let response: Response
        do {
            let location: CLLocation
            let placemark: CLPlacemark?
            if let place = argument(named: "--place") {
                guard let resolved = try await CLGeocoder().geocodeAddressString(place).first,
                    let resolvedLocation = resolved.location
                else { throw GeocodeError.notFound(place) }
                location = resolvedLocation
                placemark = resolved
            } else if let latitude = argument(named: "--latitude").flatMap(Double.init),
                let longitude = argument(named: "--longitude").flatMap(Double.init)
            {
                location = CLLocation(latitude: latitude, longitude: longitude)
                placemark = try await CLGeocoder().reverseGeocodeLocation(location).first
            } else {
                location = try await Locator().location()
                placemark =
                    CommandLine.arguments.contains("--no-geocode")
                    ? nil : try await CLGeocoder().reverseGeocodeLocation(location).first
            }
            response = Response(
                location: Location(location: location, placemark: placemark), error: nil)
        } catch {
            response = Response(location: nil, error: error.localizedDescription)
        }

        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            try encoder.encode(response).write(to: outputURL, options: .atomic)
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
        }
    }

    private static func argument(named name: String) -> String? {
        guard
            let index = CommandLine.arguments.firstIndex(of: name),
            CommandLine.arguments.indices.contains(index + 1)
        else { return nil }
        return CommandLine.arguments[index + 1]
    }
}

private enum GeocodeError: Error, LocalizedError {
    case notFound(String)

    var errorDescription: String? {
        switch self {
        case .notFound(let place): "macOS could not resolve '\(place)' to a location."
        }
    }
}

@MainActor
private final class Locator: NSObject, @preconcurrency CLLocationManagerDelegate {
    enum LocationError: Error, LocalizedError {
        case disabled
        case denied
        case unavailable

        var errorDescription: String? {
            switch self {
            case .disabled: "Location Services are disabled."
            case .denied: "Location access was denied in System Settings."
            case .unavailable: "macOS could not determine the current location."
            }
        }
    }

    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation, Error>?

    func location() async throws -> CLLocation {
        guard CLLocationManager.locationServicesEnabled() else { throw LocationError.disabled }
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest

        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            continueForAuthorization(manager.authorizationStatus)
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        continueForAuthorization(manager.authorizationStatus)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else {
            finish(.failure(LocationError.unavailable))
            return
        }
        finish(.success(location))
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish(.failure(error))
    }

    private func continueForAuthorization(_ status: CLAuthorizationStatus) {
        guard continuation != nil else { return }
        switch status {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorized, .authorizedAlways:
            if let recent = manager.location,
                recent.horizontalAccuracy >= 0,
                Date.now.timeIntervalSince(recent.timestamp) >= 0,
                Date.now.timeIntervalSince(recent.timestamp) <= 300
            {
                finish(.success(recent))
            } else {
                manager.requestLocation()
            }
        case .denied, .restricted:
            finish(.failure(LocationError.denied))
        @unknown default:
            finish(.failure(LocationError.unavailable))
        }
    }

    private func finish(_ result: Result<CLLocation, Error>) {
        guard let continuation else { return }
        self.continuation = nil
        manager.delegate = nil
        continuation.resume(with: result)
    }
}

private struct Response: Codable {
    let location: Location?
    let error: String?
}

private struct Location: Codable {
    let latitude: Double
    let longitude: Double
    let altitudeMeters: Double
    let horizontalAccuracyMeters: Double
    let measuredAt: Date
    let formattedAddress: String?
    let street: String?
    let city: String?
    let region: String?
    let postalCode: String?
    let country: String?
    let countryCode: String?
    let timeZone: String?

    init(location: CLLocation, placemark: CLPlacemark?) {
        latitude = location.coordinate.latitude
        longitude = location.coordinate.longitude
        altitudeMeters = location.altitude
        horizontalAccuracyMeters = location.horizontalAccuracy
        measuredAt = location.timestamp
        street =
            [placemark?.subThoroughfare, placemark?.thoroughfare]
            .compactMap { $0 }.joined(separator: " ").nilIfEmpty
        city = placemark?.locality
        region = placemark?.administrativeArea
        postalCode = placemark?.postalCode
        country = placemark?.country
        countryCode = placemark?.isoCountryCode
        timeZone = placemark?.timeZone?.identifier
        formattedAddress =
            [street, city, region, postalCode, country]
            .compactMap { $0 }.joined(separator: ", ").nilIfEmpty
    }
}

extension String {
    fileprivate var nilIfEmpty: String? { isEmpty ? nil : self }
}
