import CSQLite
import Foundation
import Testing

@testable import WeatherCore

@Test("Bundled SQL selects the latest weather and filters location records")
func bundledCacheQueries() throws {
    let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: url) }

    var database: OpaquePointer?
    defer { sqlite3_close(database) }
    try #require(sqlite3_open(url.path, &database) == SQLITE_OK)
    let fixture = """
        CREATE TABLE cfurl_cache_response (entry_ID, time_stamp, request_key);
        CREATE TABLE cfurl_cache_receiver_data (entry_ID, receiver_data, isDataOnFS);
        INSERT INTO cfurl_cache_response VALUES
            (1, '2026-01-01', 'https://weatherkit.apple.com/api/v2/weather/en?dataSets=locationInfo'),
            (2, '2026-01-02', 'https://weatherkit.apple.com/api/v2/weather/en?dataSets=currentWeather');
        INSERT INTO cfurl_cache_receiver_data VALUES (1, 'place', 1), (2, 'current', 1);
        """
    try #require(sqlite3_exec(database, fixture, nil, nil, nil) == SQLITE_OK)

    let store = WeatherCacheStore(databaseURL: url)
    let weather = try store.rows(queryNamed: "latest-weather")
    let locations = try store.rows(queryNamed: "location-info")
    #expect(weather.map(\.filename) == ["current", "place"])
    #expect(locations.map(\.filename) == ["place"])
}
