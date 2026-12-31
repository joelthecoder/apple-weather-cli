<p align="center">
  <img src="Assets/Orca/ProjectIcon/master.svg" width="160" alt="apple-weather-cli logo">
</p>

# apple-weather-cli

Native Apple Weather data for scripts, agents, and the terminal. No API key, developer account, third-party weather service, Weather.app window, or Shortcut is required.

The project installs the shorter `apple-weather` command. The examples below use the fictional town of Sunmere and made-up coordinates.

```console
$ apple-weather current --format text
Sunmere
☁️ Cloudy  11°C
Feels 10°C  H 18°C  L 9°C
Rain 20%  •  Wind 8 km/h  •  Humidity 74%  •  UV 1
Apple Weather · https://weatherkit.apple.com/legal-attribution.html
```

The same command can return structured JSON, shown here with `--pretty` for readability. Omit `--pretty` for identical one-line JSON:

```console
$ apple-weather current --format json --pretty
{
  "alerts" : [],
  "daily" : [],
  "generatedAt" : "2026-08-12T13:28:47Z",
  "hourly" : [],
  "location" : {
    "airQuality" : {
      "category" : {
        "color" : "#2094FA",
        "index" : 1,
        "maximumIndex" : 1,
        "minimumIndex" : 1,
        "name" : "Low Health Risk",
        "recommendation" : "Ideal air quality for outdoor activities.",
        "symbolName" : "aqi.low"
      },
      "categoryIndex" : 1,
      "expiresAt" : "2026-08-12T13:40:43Z",
      "index" : 1,
      "learnMoreURL" : "https://dynamic-link.breezometer.com/?lat=46.123&lon=-80.568&partner=apple",
      "measuredAt" : "2026-08-12T13:25:43Z",
      "pollutants" : [
        {
          "amount" : 199.94,
          "pollutant" : { "code" : 11, "name" : "co" },
          "unit" : { "code" : 0, "name" : "partsPerBillion" }
        },
        {
          "amount" : 4.06,
          "pollutant" : { "code" : 13, "name" : "pm2point5" },
          "unit" : { "code" : 1, "name" : "microgramsPerCubicMeter" }
        }
      ],
      "primaryPollutant" : {
        "code" : 7,
        "name" : "ozone"
      },
      "providerName" : "BreezoMeter",
      "scale" : "AQHI",
      "scaleIdentifier" : "CA.AQHI.2604",
      "scaleMaximumIndex" : 11,
      "scaleMinimumIndex" : 1,
      "scaleName" : "Canada (AQHI)"
    },
    "alerts" : [],
    "availability" : {
      "airQuality" : "available",
      "alerts" : "available",
      "nextHour" : "available"
    },
    "current" : {
      "asOf" : "2026-08-12T13:25:43Z",
      "condition" : {
        "artwork" : {
          "emoji" : "☁️",
          "kind" : "sfSymbol",
          "name" : "cloud",
          "renderingMode" : "multicolor"
        },
        "code" : 5,
        "name" : "cloudy"
      },
      "feelsLikeCelsius" : 10.4,
      "humidityPercent" : 74,
      "precipitationIntensityMillimetersPerHour" : 0,
      "temperatureCelsius" : 11.2,
      "uvIndex" : 1,
      "windGustMetersPerSecond" : 3.1,
      "windSpeedMetersPerSecond" : 2.2
    },
    "expiresAt" : "2026-08-12T13:30:43Z",
    "fetchedAt" : "2026-08-12T13:25:43Z",
    "id" : "46.123,-80.568",
    "location" : {
      "city" : "Sunmere",
      "country" : "Canada",
      "countryCode" : "CA",
      "isCurrentLocation" : true,
      "latitude" : 46.1234,
      "longitude" : -80.5678,
      "name" : "Sunmere",
      "region" : "ON",
      "timeZone" : "America/Toronto"
    },
    "today" : {
      "condition" : {
        "artwork" : {
          "emoji" : "🌧️",
          "kind" : "sfSymbol",
          "name" : "cloud.rain",
          "renderingMode" : "multicolor"
        },
        "code" : 22,
        "name" : "rain"
      },
      "precipitationAmountMillimeters" : 4.8,
      "precipitationChancePercent" : 20,
      "snowfallAmountMillimeters" : 0,
      "startsAt" : "2026-08-12T04:00:00Z",
      "sunrise" : "2026-08-12T12:19:08Z",
      "sunset" : "2026-08-13T03:02:02Z",
      "temperatureMaxCelsius" : 18.1,
      "temperatureMinCelsius" : 9.3
    }
  },
  "nextHour" : [],
  "schemaVersion" : 4,
  "source" : {
    "attribution" : {
      "combinedMarkDarkURL" : "https://weatherkit.apple.com/assets/branding/en/Apple_Weather_wht_en_3X_090122.png",
      "combinedMarkLightURL" : "https://weatherkit.apple.com/assets/branding/en/Apple_Weather_blk_en_3X_090122.png",
      "legalPageURL" : "https://weatherkit.apple.com/legal-attribution.html",
      "serviceName" : "Apple Weather",
      "squareMarkURL" : "https://weatherkit.apple.com/assets/branding/square-mark@3x.png"
    },
    "isPrivateImplementation" : false,
    "name" : "Apple Weather",
    "refresh" : {
      "completedAt" : "2026-08-12T13:28:47Z",
      "outcome" : "updated",
      "requestedAt" : "2026-08-12T13:28:46Z"
    },
    "transport" : "Public WeatherKit live service"
  }
}
```

Values above are illustrative; fields are omitted when unavailable. See the [weather value guide](Documentation/FIELD_GUIDE.md) for units, scales, ranges, and code meanings.

```bash
apple-weather current --format json --pretty
apple-weather forecast "Austin, Texas" --json --pretty
apple-weather at '40.7128, -74.0060' --format json --pretty
```

## The process

Live weather uses one supported application flow:

```text
current location, city, or coordinate
  -> macOS Core Location / native geocoding
  -> latitude and longitude
  -> public WeatherKit WeatherService
  -> native Codable response
  -> schema-v4 normalizer
  -> terminal text, JSON, or JSONL
```

The three live entry points differ only in how they obtain a coordinate:

- `current` asks the installed Core Location helper for the Mac's current position.
- `forecast "City"` resolves a city or address with native macOS forward geocoding.
- `at 'LAT, LON'` uses the supplied coordinate and native reverse geocoding.

The CLI then runs its bundled Swift source through Apple's signed `xcrun swift` host and calls public `WeatherKit.WeatherService`. The complete response returns directly to the CLI; Weather.app is not opened and its database is not part of the live request.

WeatherKit supplies current conditions, hourly and daily forecasts, next-hour precipitation, alerts, regional air quality and pollutant concentrations, weather changes, and historical comparisons. Each live result also reports whether air quality, alerts, and next-hour precipitation are `available`, `temporarilyUnavailable`, or `unsupported` at that coordinate. “Historical comparisons” are live WeatherKit products such as how current conditions compare with typical values. They are not a local archive of every past observation.

### Current-location permission

The first `apple-weather current` call may show the normal macOS Location Services prompt for the helper named **apple-weather-cli**. `make install` signs that helper with an available Apple Development identity and keeps the stable bundle identifier `com.joelthecoder.weathercli.location`, allowing macOS to remember the decision across rebuilds signed with the same identity. Upgrading from the former `dev.joel.apple-weather.location` identity requires one new permission decision; the last saved location is migrated automatically.

After permission is granted:

- the most recent location and address are cached for five minutes in a mode-`0600` file;
- requests after the five-minute window can ask Core Location for a fresh fix without presenting the authorization prompt again;
- `current --fresh-location` bypasses the five-minute cache;
- `current --no-locate` never contacts Core Location and uses the last saved fix.

If no saved fix exists, run `apple-weather current` once before using `--no-locate`.

### Optional Weather.app cache

Weather.app's local cache is an independent, optional offline source. It is used by commands that operate on Weather.app's saved places:

```text
Weather.app CFURL Cache.db (opened read-only)
  -> newest response file for each saved coordinate
  -> bounds-checked WeatherKit v2 FlatBuffer decoder
  -> schema-v4 models
```

Use it explicitly with `--cached`, or use `locations`, `show`, and `all` for saved-place workflows. A public WeatherKit live request does not insert a new row into Weather.app's sandboxed database.

The cache is useful for:

- immediate offline reads;
- Weather.app's saved-place names and coordinate index;
- app-only cached fields such as news and data notices;
- the last response snapshots that Weather.app previously stored.

It is not required for `current`, `forecast`, or `at` in live mode.

## Install

Requirements:

- macOS 15 or newer for live WeatherKit;
- Xcode or Xcode Command Line Tools, providing `xcrun swift`;
- network access for live requests;
- [mise](https://mise.jdx.dev/) for the pinned development toolchain when building from source.

Install with:

```bash
mise install
make install
apple-weather doctor
```

This installs:

- `~/.local/bin/apple-weather`;
- the signed Core Location/geocoding helper under `~/.local/libexec/apple-weather`;
- the CLI's schema and live WeatherKit resources.

Ensure `~/.local/bin` is on `PATH`. To use another prefix:

```bash
make install INSTALL_DIR=/usr/local/bin
```

When no Apple Development identity is available, installation falls back to ad-hoc signing. The helper still works, but macOS may ask for Location permission again after its code changes. A stable development signature is preferred.

## Commands

### Live current location

```bash
apple-weather
apple-weather current
apple-weather current --format json --pretty
apple-weather current --format text --units auto
apple-weather current --format text --units metric
apple-weather current --format text --units imperial
apple-weather current --no-locate
apple-weather current --fresh-location
```

`current` does not require Weather.app's cache unless `--cached` is supplied.

### Live city or address

```bash
apple-weather forecast "Tokyo"
apple-weather forecast "Austin, Texas" --json --pretty
```

macOS resolves the text to a coordinate, then the CLI fetches a schema-v4 WeatherKit forecast. Current-location permission is not required.

### Live coordinate

```bash
apple-weather at '48.857, 2.352'
apple-weather at '40.7128, -74.0060' --format json --pretty
```

Supplying a coordinate does not require current-location permission.

### Saved places and offline data

```bash
apple-weather locations --cached --format json --pretty
apple-weather show Vancouver --cached
apple-weather show 49.260,-123.114 --cached --pretty
apple-weather all --cached --pretty
apple-weather all --cached --jsonl
```

Without `--cached`, `show` and `all` use the cached saved-place index and refresh those coordinates through public WeatherKit.

### Bounded and selective output

```bash
apple-weather current --hourly 6 --daily 3 --minutes 12 --pretty
apple-weather current --include current --pretty
apple-weather current --include location,current,today,air-quality,alerts --pretty
apple-weather current --include location,current,hourly,daily --hourly 6 --daily 3 --pretty
apple-weather current --full --pretty
```

Available `--include` sections:

| Section | Contents | Default bound |
|---|---|---:|
| `location` | Place identity, coordinate, address, and time zone | one object |
| `current` | Conditions, temperature, humidity, UV, wind, and precipitation | one object |
| `today` | High/low, precipitation, sunrise, and sunset | one object |
| `air-quality` | Regional index/category, provider, and pollutant concentrations | one object |
| `alerts` | Compact active-alert summaries | all active summaries |
| `alert-details` | Complete active-alert records | all active records |
| `hourly` | Hourly forecast records | 6 |
| `daily` | Daily forecast records | 3 |
| `next-hour` | Minute precipitation records | 12 |

The numeric horizon options imply their corresponding section. `--alerts` implies `alert-details`. `--include` produces JSON and cannot be combined with `--format text` or `--full`.

### Diagnostics and schema

```bash
apple-weather doctor
apple-weather location --pretty
apple-weather schema > schema-v4.json
```

`doctor` verifies native geocoding and public WeatherKit without requesting the current location. It reports the Weather.app cache separately when that optional source is available.

## Output contract

Live and cache-backed rich commands use schema version 4. Property names include their normalized units, dates use ISO 8601, and unavailable optional values are omitted.

```json
{
  "schemaVersion": 4,
  "source": {
    "name": "Apple Weather",
    "transport": "Public WeatherKit live service",
    "isPrivateImplementation": false,
    "attribution": {
      "serviceName": "Apple Weather",
      "legalPageURL": "https://weatherkit.apple.com/legal-attribution.html"
    },
    "refresh": {
      "outcome": "updated"
    }
  }
}
```

Direct `current`, `forecast`, and `at` live responses report `isPrivateImplementation: false`. Cache responses—and saved-place live responses enriched from that cache—report `true` because Weather.app's storage layout is an implementation detail.

Machine JSON always uses canonical SI fields such as `temperatureCelsius` and `windSpeedMetersPerSecond`. `--units auto|metric|imperial` changes terminal presentation only.

### Value index

| Values | How to read them |
|---|---|
| Air quality | Read `category.name`, `scaleName`, and the scale min/max with `index`; full output includes every regional category. |
| Dataset availability | `available` means returned, `temporarilyUnavailable` means try later, and `unsupported` means the product is not offered there. |
| Alerts | Read `severity`, `urgency`, `certainty`, and `responses` by their `name`, not raw `code`. |
| UV | `0–2` low, `3–5` moderate, `6–7` high, `8–10` very high, `11+` extreme. |
| Wind | Speeds are m/s; direction is degrees clockwise from true north. |
| Pressure and visibility | Sea-level pressure is millibars; visibility is meters. |
| Rain and snow | Chance is `%`, amount is `mm`, intensity is `mm/hour`; these are different quantities. |
| Conditions and other codes | Every raw integer `code` has a normalized companion `name`; applications should use the name. |

For meanings, ranges, units, and code tables, see the [weather value guide](Documentation/FIELD_GUIDE.md). For every response shape and property, see [Documentation/JSON.md](Documentation/JSON.md). The machine contract is available as [JSON Schema](Sources/WeatherCLI/Resources/schema-v4.json) or from `apple-weather schema`.

## Condition artwork

Conditions include a stable name, the CLI's normalized numeric code, native SF Symbol metadata, and a portable emoji:

```json
{
  "code": 30,
  "name": "thunderstorms",
  "artwork": {
    "emoji": "⛈️",
    "kind": "sfSymbol",
    "name": "cloud.bolt.rain.fill",
    "renderingMode": "multicolor"
  }
}
```

Apple clients can render `artwork.name` with SF Symbols. Terminals and non-Apple clients can use `artwork.emoji`.

## Architecture

```text
apple-weather
├── stable Core Location / native geocoding helper
├── public WeatherKit client in Apple's signed Swift host
├── schema-v4 Codable normalizer and projections
├── optional read-only Weather.app cache repository
│   └── bounds-checked WeatherKit v2 FlatBuffer decoder
└── terminal, JSON, and JSONL renderers
```

The cache repository opens SQLite with `SQLITE_OPEN_READONLY`. It never mutates Weather.app's database. Live commands do not open Weather.app.

See [How it works](Documentation/HOW_IT_WORKS.md) for the detailed data flow and cache decoder layout.

## Automator

The included **Show Weather** Quick Action uses Automator's built-in **Run Shell Script** action to call the CLI directly:

```bash
make install-automator
```

It appears in Services/Quick Actions and runs `apple-weather current`.

## Icon assets

- [Project logo](Assets/Orca/ProjectIcon/) contains the editable SVG and the PNG used in Orca.
- [Assets/weather-glass.svg](Assets/weather-glass.svg) is the flattened source.
- [Assets/IconLayers](Assets/IconLayers) contains the layered SVG artwork.
- [Assets/apple-weather.icns](Assets/apple-weather.icns) is the installed helper icon.

Rebuild the icon representations with:

```bash
brew install librsvg
make icons
```

## Development

```bash
mise install
make check
make build
make install
```

`make check` checks formatting, runs the tests with the versions in `Package.resolved`, and compares the CLI's `schema` output with the bundled JSON source. Tests use synthetic data and a temporary SQLite database. On macOS the build includes the CoreLocation helper and the check also type-checks the WeatherKit script. Neither check requests your location or contacts WeatherKit.

After changing package versions, run `make resolve` and include the updated `Package.resolved` with the manifest.

### GitHub Actions

[CI](.github/workflows/ci.yml) runs one Ubuntu job for code and build changes pushed to `master` or submitted in a review-ready pull request targeting `master`. It skips documentation and artwork changes, cancels superseded runs, and limits each job to five minutes. It uses the runner's Swift installation with `make check SWIFT=swift`.

For changes to the location helper or WeatherKit script, run `make check` on a Mac or choose **Actions → CI → Run workflow** for a macOS job. Linux covers the offline tests and CLI packaging. Live weather and location still require macOS.

## License

[MIT](LICENSE) © 2026 joelthecoder.
