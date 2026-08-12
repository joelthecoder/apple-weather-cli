# How apple-weather works

`apple-weather` combines live native WeatherKit data with read-only data that Weather.app has stored for the current macOS user. It contains no API key and never launches, impersonates, or injects code into Weather.app.

## Data flow

```mermaid
flowchart LR
    CURRENT[Current Location] --> GEO[Core Location / native geocoding]
    CITY[City or Address] --> GEO
    COORD[Coordinate] --> GEO
    GEO -->|coordinates| CLI[apple-weather CLI]
    CLI --> HOST[Apple-signed xcrun swift host]
    HOST -->|WeatherService| SERVICE[Public WeatherKit]
    SERVICE --> LIVE[Codable live payload]
    LIVE --> NORMALIZE[LiveWeatherClient normalizer]

    APP[Weather.app prior local data] --> CACHE[CFURL cache]
    CACHE --> DB[Cache.db]
    CACHE --> FILES[fsCachedData files]
    DB -->|named read-only SQL| REPO[WeatherCacheStore]
    REPO -->|filename + request URL| FILES
    FILES --> FBR[Bounds-checked FlatBufferReader]
    FBR --> DECODER[WeatherCacheDecoder]
    DECODER --> MODEL[Typed cached schema-v4 models]
    NORMALIZE --> MODEL
    MODEL --> PROJECTION[summary / detail / full projections]
    PROJECTION --> JSON[JSON, JSONL, or terminal text]

```

## 1. Finding weather responses

Weather uses the standard CFURL cache layout inside its sandbox:

```text
~/Library/Containers/com.apple.weather/Data/Library/Caches/com.apple.weather/
├── Cache.db
└── fsCachedData/
```

[`WeatherCacheStore.swift`](../Sources/WeatherCore/WeatherCacheStore.swift) opens `Cache.db` with `SQLITE_OPEN_READONLY`. Named queries in [`Sources/WeatherCore/Resources`](../Sources/WeatherCore/Resources) join CFURL's response and receiver-data records. The request URL provides rounded latitude, longitude, and time zone; the receiver record points to the binary response file.

The newest valid response is selected per coordinate. This matters because Weather may refresh the current place without refreshing every watched place in the same transaction. A partial refresh therefore never makes the other saved locations disappear from CLI output.

## 2. Decoding the binary payload

The response body is a WeatherKit v2 FlatBuffer, not JSON. Apple does not ship the corresponding public `.fbs` schema.

The decoder was reconstructed by correlating:

1. exported `WeatherData.WK2_*` model creation symbols and their exact parameter order;
2. FlatBuffer table/vtable layout;
3. known values displayed by Weather.app;
4. multiple cached payloads with different conditions, alerts, forecasts, and air quality;
5. small FlatBuffers constructed directly in the test suite.

A FlatBuffer table starts with a signed offset back to its vtable. Each vtable slot contains the byte offset of one optional field in the object. [`FlatBufferReader.swift`](../Sources/WeatherCore/FlatBufferReader.swift) implements only the required primitives:

- root and nested tables;
- scalar integers, floats, and booleans;
- UTF-8 strings;
- byte/string vectors and vectors of tables;
- absent-field/default-value handling;
- bounds checking before every read.

[`WeatherCacheDecoder.swift`](../Sources/WeatherCore/WeatherCacheDecoder.swift) then assigns the verified field slots to typed Swift structures. It does not link against Apple's private frameworks, invoke private symbols, or use unsafe reflection at runtime.

### Verified root-table map

The top-level slots currently decoded are:

| Root slot | Payload |
|---:|---|
| `0` | Air quality and provider metadata |
| `1` | Current conditions and provider metadata |
| `2` | Daily forecast collection |
| `3` | Hourly forecast collection |
| `4` | Next-hour precipitation collection |
| `5` | Weather news placements and article links |
| `6` | Severe-weather alert collection |
| `7` | Forecast change trends |
| `8` | Historical comparisons |
| `9` | Location identity and time zone |
| `13` | Provider data notice |

Nested tables have their own reconstructed vtables. A few current-condition examples make the process concrete:

| Current field | Decoded value | Binary type |
|---:|---|---|
| `1` | Observation time | Unix timestamp (`UInt32`) |
| `6` | Condition code | `UInt8` |
| `7` | Daylight state | Boolean byte |
| `8` | Relative humidity | Signed percent byte |
| `23` | Pressure | IEEE-754 `Float32` |
| `31` | Temperature | IEEE-754 `Float32` |
| `32` | Feels-like temperature | IEEE-754 `Float32` |
| `35` | UV index | `UInt8` |
| `37` | Wind direction | `UInt16` |
| `38` | Wind gust | IEEE-754 `Float32` |
| `39` | Wind speed | IEEE-754 `Float32` |

The same process was applied to every dataset requested by Weather's normal cache request: provider metadata, precipitation-by-type ranges, daily day parts, minute narratives, alert event text and response classifications, pollutants, moon phases, Weather news placements, forecast changes, and historical comparisons. Reserved fields stay reserved rather than receiving guessed names. Raw coded values are retained next to normalized names, so a future value does not silently collapse into a known condition.

## 3. Live request behavior

Unless `--cached` is supplied, the CLI runs the bundled `live-weather.swift` resource through Apple's signed Swift host:

```text
xcrun swift live-weather.swift latitude longitude ...
```

The script imports `WeatherKit`, calls `WeatherService.shared.weather(for:)`, requests historical comparisons and official WeatherKit attribution, and encodes the native `Codable` models. On macOS 26 that representation also carries dataset availability, regional air-quality scales, pollutant concentrations, and weather changes. `LiveWeatherClient` decodes and normalizes the response into schema v4, while retaining Weather.app-only cached news and notices.

Why the signed host? A plain ad-hoc CLI reaches `com.apple.weatherkit.authservice` but is rejected because it lacks a provisioned WeatherKit entitlement. Apple's signed Swift interpreter is accepted as a development host. The project executes source inside that unmodified host; it does not copy an entitlement, patch a signature, inject a process, or masquerade as Weather.app. This is unsupported integration plumbing and may change in a future macOS/Xcode release.

`--cached` skips `xcrun`, networking, and live normalization entirely. Neither path opens Weather.app. `source.refresh.requestedAt` and `completedAt` expose request timing structurally without contaminating JSON stdout with warnings. Every document carries Apple Weather's legal-attribution URL; live documents also carry the official light, dark, and square mark URLs returned by WeatherKit.

## 4. Location and uncached places

`current` asks Core Location for a coordinate by default and emits the reverse-geocoded address as structured fields. Live current weather no longer requires a matching Weather.app cache row:

```bash
apple-weather location
apple-weather current
apple-weather current --no-locate
apple-weather all --include-precise-location
```

Those commands launch the `apple-weather-cli` helper app so macOS can present a recognizable Core Location permission identity. `make install` uses an available Apple Development identity and registers the bundle with Launch Services, giving rebuilds a stable designated requirement; it falls back to ad-hoc signing when no identity exists. The helper accepts a recent, accurate fix already maintained by Core Location instead of needlessly waiting for another scan. The coordinate and reverse-geocoded address are then cached for five minutes to avoid relaunching the helper on repeated calls. `--fresh-location` bypasses that disk cache, while `--no-locate` skips Location Services.

`forecast` uses native forward geocoding for a city or address. `at` uses the supplied coordinate and native reverse geocoding. Both feed the resolved coordinate directly into the same WeatherKit/schema-v4 path as `current`, without requesting current-location permission.

## 5. Output projections

The in-memory model always retains the full decoded response. Commands project it at the output boundary:

```text
full model (~megabytes for many places)
├── location index       apple-weather locations
├── one-place detail     apple-weather / current / show
├── sparse sections      --include current,today,...
├── all summaries        apple-weather all
├── bounded collections  show --hourly N --daily N --minutes N
└── unprojected payload  --full
```

This keeps the decoder lossless while giving scripts and LLM tools bounded, predictable context. See [`JSON.md`](JSON.md) for every property and command shape.

## Security and stability boundary

- Database access is read-only; the CLI never mutates Weather's cache.
- No Apple credentials, tokens, code signatures, or entitlements are copied.
- No process injection, binary patching, entitlement spoofing, or Weather.app identity masquerading is used.
- Precise addresses are omitted unless explicitly requested.
- The cache schema and FlatBuffer field layout are private implementation details and may change after a macOS update.
- `schemaVersion` versions this project's JSON contract, not Apple's private storage format.
