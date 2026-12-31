import CSQLite
import Foundation

struct WeatherCacheStore: Sendable {
    enum StoreError: Error, LocalizedError {
        case missingQuery(String)
        case sqlite(String)

        var errorDescription: String? {
            switch self {
            case .missingQuery(let name):
                "The bundled cache query '\(name)' is missing."
            case .sqlite(let message):
                message
            }
        }
    }

    let databaseURL: URL

    func rows(queryNamed name: String) throws -> [WeatherCacheRow] {
        guard
            let queryURL = Bundle.module.url(
                forResource: name, withExtension: "sql", subdirectory: "Resources")
        else {
            throw StoreError.missingQuery(name)
        }
        let sql = try String(contentsOf: queryURL, encoding: .utf8)

        var database: OpaquePointer?
        guard
            sqlite3_open_v2(databaseURL.path, &database, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
            let database
        else {
            defer { if let database { sqlite3_close(database) } }
            throw StoreError.sqlite("Could not open Cache.db read-only.")
        }
        defer { sqlite3_close(database) }

        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK,
            let statement
        else {
            throw StoreError.sqlite(message(from: database))
        }
        defer { sqlite3_finalize(statement) }

        var rows: [WeatherCacheRow] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW:
                guard
                    let timestamp = text(statement, column: 0),
                    let requestKey = text(statement, column: 1),
                    let filename = text(statement, column: 2)
                else {
                    throw StoreError.sqlite("Weather cache contained an incomplete row.")
                }
                rows.append(
                    WeatherCacheRow(
                        timestamp: timestamp,
                        requestKey: requestKey,
                        filename: filename
                    )
                )
            case SQLITE_DONE:
                return rows
            default:
                throw StoreError.sqlite(message(from: database))
            }
        }
    }

    private func text(_ statement: OpaquePointer, column: Int32) -> String? {
        guard let value = sqlite3_column_text(statement, column) else { return nil }
        return String(cString: value)
    }

    private func message(from database: OpaquePointer) -> String {
        String(cString: sqlite3_errmsg(database))
    }
}

struct WeatherCacheRow: Sendable {
    let timestamp: String
    let requestKey: String
    let filename: String
}
