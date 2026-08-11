import Foundation

public struct PayloadParser: Sendable {
    public enum ParseError: Error, Equatable, LocalizedError {
        case emptyPayload
        case unsupportedSchema(String)
        case missingField(String)

        public var errorDescription: String? {
            switch self {
            case .emptyPayload:
                "Apple Weather returned no data."
            case .unsupportedSchema(let schema):
                "The Apple Weather shortcut returned unsupported schema '\(schema)'."
            case .missingField(let field):
                "The Apple Weather shortcut omitted required field '\(field)'."
            }
        }
    }

    public init() {}

    public func parse(_ payload: String) throws -> WeatherReport {
        guard !payload.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ParseError.emptyPayload
        }

        var fields: [String: String] = [:]
        var currentKey: String?
        for line in payload.split(separator: "\n", omittingEmptySubsequences: false) {
            let parts = line.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            if parts.count == 2 {
                let key = String(parts[0])
                fields[key] = String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines)
                currentKey = key
            } else if let currentKey {
                let continuation = String(line).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !continuation.isEmpty else { continue }
                fields[currentKey, default: ""] += "\n\(continuation)"
            }
        }

        guard let schema = fields["schema"] else {
            throw ParseError.missingField("schema")
        }
        guard schema == "1" else {
            throw ParseError.unsupportedSchema(schema)
        }

        return WeatherReport(
            location: try required("location", in: fields),
            condition: try required("condition", in: fields),
            temperature: try required("temperature", in: fields),
            feelsLike: fields["feelsLike", default: ""],
            high: fields["high", default: ""],
            low: fields["low", default: ""],
            humidity: fields["humidity", default: ""],
            precipitationChance: fields["precipitationChance", default: ""],
            windSpeed: fields["windSpeed", default: ""],
            uvIndex: fields["uvIndex", default: ""]
        )
    }

    private func required(_ key: String, in fields: [String: String]) throws -> String {
        guard let value = fields[key], !value.isEmpty else {
            throw ParseError.missingField(key)
        }
        return value
    }
}
