<p align="center">
  <img src="Assets/weather-glass.svg" width="180" alt="apple-weather-cli icon">
</p>

# apple-weather-cli

Native Apple Weather data for scripts, agents, and the terminal. No API key, JWT, developer account, or third-party weather service.

```console
$ apple-weather current --format json --pretty | jq '.location | {location, current}'
{
  "location": {
    "latitude": 46.123,
    "longitude": -80.568,
    "name": "Sunmere",
    "city": "Sunmere",
    "region": "ON",
    "postalCode": "X0X 0X0",
    "country": "Canada",
    "countryCode": "CA",
    "formattedAddress": "16 Example St, Sunmere, ON, X0X 0X0, Canada",
    "timeZone": "America/Toronto"
  },
  "current": {
    "asOf": "2026-08-11T18:26:28Z",
    "condition": {
      "artwork": {
        "emoji": "☁️",
        "kind": "sfSymbol",
        "name": "cloud.fill",
        "renderingMode": "multicolor"
      },
      "code": 5,
      "name": "cloudy"
    },
    "feelsLikeCelsius": 16.4,
    "humidityPercent": 77,
    "precipitationIntensityMillimetersPerHour": 0,
    "temperatureCelsius": 16.2,
    "uvIndex": 3,
    "windGustMetersPerSecond": 2.5,
    "windSpeedMetersPerSecond": 1.6
  }
}
```

The project is named `apple-weather-cli`; its executable is deliberately the shorter `apple-weather`. The command describes the data source, is pleasant to type, and avoids colliding with existing Homebrew commands named `weather`.

## The decoder

This is not a wrapper around an undocumented HTTP endpoint. Live requests run a bundled Swift script in Apple's signed `xcrun swift` host and call native `WeatherService`; Weather.app is never launched. Weather.app's local CFURL cache supplies watched-place identity plus app-only news and notice fields, and remains the instant `--cached` fallback.

The decoder was reconstructed by correlating Weather's exported data-model creation symbols and parameter order, FlatBuffer vtable structure, known values visible in Weather.app, and cached payloads containing different forecasts, alerts, and air-quality readings. Small FlatBuffers built directly in the test suite lock those discoveries down without requiring live weather or fixture data copied from a user account.

At runtime the CLI:

1. opens Weather's CFURL SQLite database read-only and selects the newest valid binary response for each coordinate;
2. decodes cached WeatherKit v2 FlatBuffers for watched-place identity and every app-only cached dataset;
3. unless `--cached` is present, passes those coordinates to native WeatherKit through Apple's signed Swift toolchain host;
4. decodes WeatherKit's live `Codable` representation and merges it with app-only cached news/notices;
5. preserves numeric enum values alongside normalized names and projects the result into bounded, versioned JSON.

For one concrete cached slice, current conditions live at root slot `1`; condition is field `6`, daylight is `7`, temperature is `31`, and feels-like is `32`. Those positions are part of this project's reconstructed compatibility layer—not a public Apple API. The implementation invokes no private symbol, mutates no Weather data, and modifies no Apple executable, signature, or entitlement. See [How it works](Documentation/HOW_IT_WORKS.md) for the complete data-flow diagram and verified table map.

## What it returns

Plain `apple-weather` fetches live conditions for the selected Weather place and emits a compact, versioned JSON detail document when piped. Larger collections are opt-in:

- current conditions and explicit SI units;
- hourly, 10-day, and next-hour precipitation forecasts;
- severe-weather alerts, messages, sources, and detail links;
- air-quality index and individual pollutants;
- sunrise/twilight, moon data, wind, visibility, pressure, snowfall, precipitation totals, and precipitation-by-type ranges;
- day-part forecasts, next-hour narratives, Weather news placements, forecast changes, and historical comparisons;
- location names, coordinates, time zones, cache freshness, and refresh outcome;
- native SF Symbol metadata and a portable emoji for every condition.

```bash
apple-weather --cached | jq '{
  place: .location.location.name,
  temperature: .location.current.temperatureCelsius,
  condition: .location.current.condition.name,
  artwork: .location.current.condition.artwork.name,
  emoji: .location.current.condition.artwork.emoji,
  alerts: [.location.alerts[].description]
}'
```

The top-level `schemaVersion` is currently `4`. Property names include their normalized unit (`temperatureCelsius`, `windSpeedMetersPerSecond`, and so on), dates are ISO 8601, and optional unavailable values are omitted. A live request reports `source.refresh.outcome: "updated"`; `--cached` reports `"skipped"`.

### Condition artwork

Apple's animated Weather backgrounds are private rendering assets, not stable payload URLs. The JSON therefore returns native SF Symbol metadata plus a cross-platform Unicode fallback rather than inventing a URL or copying private artwork:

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

- `code` is Apple's decoded numeric weather-condition value. Preserve it so future unknown values remain distinguishable.
- `name` is the CLI's stable, script-friendly condition name.
- `artwork.kind` identifies the asset system; it is currently always `sfSymbol`.
- `artwork.name` is passed directly to `Image(systemName:)` in SwiftUI or `NSImage(systemSymbolName:accessibilityDescription:)` in AppKit.
- `artwork.renderingMode` requests the symbol's native multicolor palette. The OS supplies the vector artwork, so it remains sharp and can improve with macOS without a CLI update.
- `artwork.emoji` is the portable fallback for terminals, browsers, chat, reports, and non-Apple clients. Its appearance follows the consumer's emoji font.

The same condition can use day and night artwork. Use the supplied value instead of deriving one from `name`:

| Conditions | Day artwork | Night artwork | Day/night emoji |
|---|---|---|---|
| `clear` | `sun.max.fill` | `moon.stars.fill` | ☀️ / 🌙 |
| `hot` | `sun.max.fill` | `moon.stars.fill` | 🥵 / 🥵 |
| `mostlyClear` | `sun.max.fill` | `moon.fill` | 🌤️ / 🌙 |
| `partlyCloudy`, `mostlyCloudy` | `cloud.sun.fill` | `cloud.moon.fill` | 🌤️ / ☁️ |
| `drizzle`, `sunShowers` | `cloud.sun.rain.fill` | `cloud.moon.rain.fill` | 🌦️ / 🌦️ |

All condition variants currently decoded are:

| Conditions | SF Symbol | Emoji |
|---|---|---|
| `cloudy` | `cloud.fill` | ☁️ |
| `rain`, `heavyRain` | `cloud.rain.fill` | 🌧️ |
| `freezingDrizzle`, `freezingRain`, `sleet`, `wintryMix` | `cloud.sleet.fill` | ❄️ |
| `flurries`, `snow`, `heavySnow`, `sunFlurries` | `cloud.snow.fill` | 🌨️ |
| `blizzard`, `blowingSnow` | `wind.snow` | 🌨️ |
| `isolatedThunderstorms`, `scatteredThunderstorms`, `strongStorms`, `thunderstorms` | `cloud.bolt.rain.fill` | ⛈️ |
| `tropicalStorm`, `hurricane` | `hurricane` | 🌀 |
| `foggy` | `cloud.fog.fill` | 🌫️ |
| `haze`, `smoky` | `sun.haze.fill` | 🌫️ |
| `windy`, `breezy`, `blowingDust` | `wind` | 💨 |
| `hail` | `cloud.hail.fill` | 🌨️ |
| `frigid` | `thermometer.snowflake` | 🥶 |
| an unknown future condition | `cloud.fill` fallback | 🌡️ |

These are compact, semantic condition icons—not the full-screen animated scene shown by Weather.app. Non-Apple clients can render `artwork.emoji` directly or map the stable condition `name` to their own icon set.

## Requirements

### Runtime

- macOS 15 Sequoia or newer for live WeatherKit; the cache decoder itself targets macOS 13 and is currently verified against Weather 6.0 on macOS 26.3.
- Apple's built-in Weather app, opened at least once so its local cache exists.
- Xcode or Xcode Command Line Tools providing Apple's signed `xcrun swift` host.
- Network access for live requests; `--cached` is offline and does not launch Weather.app.
- Location Services permission for **apple-weather-cli**. `current` uses it to select the actual current place and include its structured address; `--no-locate` disables that lookup.
- Shortcuts is optional and used only by `forecast` and `at` for uncached searches.

Weather's local storage is an undocumented implementation detail and can change in a macOS update. The CLI reports `isPrivateImplementation: true` in every rich response instead of pretending this is a public contract.

### Build

- [mise](https://mise.jdx.dev/) for the pinned toolchain.
- Xcode or Xcode Command Line Tools with a macOS SDK and WeatherKit framework.
- Swift 6.3.3, pinned in [`.mise.toml`](.mise.toml). Development is verified with Xcode 26.6 on Apple Silicon.

The package targets macOS 13, uses Swift 6 language mode and strict concurrency, Swift Package Manager, [swift-argument-parser 1.8.2](https://github.com/apple/swift-argument-parser), Swift Testing, Core Location, and the system SQLite library.

Optional maintainer tools:

- `librsvg` (`rsvg-convert`) to rebuild `.icns` from the SVG;
- Icon Composer to edit the supplied 1024 × 1024 layered SVG sources;
- [Cherri 2.3.0](https://github.com/electrikmilk/cherri) only to rebuild the optional signed Shortcut.

## Install

```bash
mise install
make install
apple-weather doctor
```

This installs:

- `~/.local/bin/apple-weather`;
- a small Core Location helper, visibly named `apple-weather-cli`, under `~/.local/libexec/apple-weather`;
- the CLI's optional Shortcut import resource.

Ensure `~/.local/bin` is on `PATH`. To use another prefix:

```bash
make install INSTALL_DIR=/usr/local/bin
```

Run plain `make` for the full demo-scene command menu.

## Commands

```bash
# Compact current place: terminal text interactively, bounded JSON when piped
apple-weather
apple-weather --cached --pretty

# Discover watched/cached places and their stable coordinate IDs
apple-weather locations
apple-weather locations --cached --format json --pretty

# Select one cached place by unique name or by the ID printed above
apple-weather show Vancouver
apple-weather show 49.260,-123.114 --pretty

# Add only the forecast horizons needed by the caller
apple-weather show Vancouver --hourly 6 --daily 3 --minutes 12 --alerts --pretty

# Sparse JSON containing only named sections
apple-weather current --include current --pretty
apple-weather show Vancouver --include location,current,today,air-quality,alerts --pretty
apple-weather show Vancouver --include location,current,hourly,daily --hourly 6 --daily 3 --pretty

# Compact summaries for every place (~18 KB for 12 places)
apple-weather all --pretty
apple-weather all --jsonl --cached

# Lossless response; deliberately huge (~2.6 MB for 12 places)
apple-weather all --full --pretty
apple-weather show Vancouver --full

# Immediate cache read with no network request
apple-weather show Vancouver --cached

# Live WeatherKit request without opening Weather.app
apple-weather show Vancouver

# Explicit current-location views
apple-weather current
apple-weather current --no-locate # skip Location Services and use the first cached place
apple-weather current --fresh-location # bypass the five-minute location/address cache
apple-weather current --format text --units auto
apple-weather current --format text --units metric
apple-weather current --format text --units imperial
apple-weather current --hourly 6 --daily 3 --pretty

# Measure total CLI latency; JSON stdout stays clean
time apple-weather current --format json >/dev/null

# Inspect structured live-request timestamps
apple-weather current --format json | jq '.source.refresh'

# Ask macOS for an exact current coordinate and reverse-geocoded address
apple-weather location --pretty
apple-weather all --include-precise-location --pretty

# Optional uncached address or coordinate lookup via Shortcuts
apple-weather setup
apple-weather forecast "Tokyo" --json --pretty
apple-weather at '48.857, 2.352' --format json --pretty

# Installation diagnostics
apple-weather doctor

# Machine-readable schema for MCP/tool generation and validation
apple-weather schema > schema-v4.json
```

### Selective JSON with `--include`

`--include` is available on the default command, `current`, and `show`. It is a comma-separated, exact section projection. When present, unrequested sections are omitted rather than emitted as empty objects or arrays. The schema envelope (`schemaVersion`, `generatedAt`, and `source`) plus the stable coordinate `id` always remain so every response is versioned, attributable, and identifiable.

| Section | Contents | Default bound |
|---|---|---:|
| `location` | Place name, exact current coordinate, formatted address, street, city, region, postal code, country, country code, time zone, and current-location marker | one object |
| `current` | Observation time, condition/artwork/emoji, temperature, humidity, UV, wind, and precipitation summary | one object |
| `today` | Today's condition, high/low, precipitation/snowfall, sunrise, and sunset summary | one object |
| `air-quality` | AQ index, scale, category, and primary pollutant summary | one object |
| `alerts` | Compact active-alert descriptions, severity, source, times, and detail URL | all active summaries |
| `alert-details` | Complete active alerts including areas, classifications, attribution, and localized messages | all active records |
| `hourly` | Rich hourly forecast records | 6; override with `--hourly N` |
| `daily` | Rich daily forecast records | 3; override with `--daily N` |
| `next-hour` | Minute precipitation records | 12; override with `--minutes N` |

The numeric horizon flags imply their matching section even if it is absent from the list. Likewise, `--alerts` implies `alert-details`. `--include` always produces JSON and cannot be combined with `--format text` or `--full`.

Use `--include` for predictable section-level tool responses, `jq` for one-off leaf-field extraction, and `--full` only for lossless debugging or decoder research. Without `--include`, all existing compact command shapes remain unchanged.

As a rough real-cache comparison, `current --include current` is about 0.7 KB, the normal compact current document about 2 KB, and one `current --full` payload about 230 KB. Exact sizes vary with alerts and forecast availability.

`show Sunmere` can be ambiguous when Weather contains Current Location, Home, and a saved Sunmere. `locations` prints IDs such as `46.230,-80.670`; passing that ID selects exactly one record. `show --lat 49.260 --lon=-123.114` also selects the nearest cached coordinate. Use `at 'latitude, longitude'` for a coordinate not in the cache.

For command-by-command response shapes, every JSON property, and LLM/MCP guidance, see [`Documentation/JSON.md`](Documentation/JSON.md). The same contract is available as [JSON Schema](Sources/WeatherCLI/Resources/schema-v4.json) or from `apple-weather schema`.

Human-readable output uses the same portable condition emoji. `--units auto|metric|imperial` controls temperature and wind display; `auto` is the default and follows the Mac's Language & Region measurement system. The explicit overrides produce °C/km/h or °F/mph regardless of system settings. UK automatic formatting uses °C with mph.

If `--units` is omitted, the CLI uses `auto`:

```bash
apple-weather current                 # macOS system preference
apple-weather current --units auto    # identical behavior
apple-weather current --units metric  # force °C and km/h
apple-weather current --units imperial # force °F and mph
```

Machine JSON remains canonical SI with unit-bearing names such as `temperatureCelsius` and `windSpeedMetersPerSecond`, so a display flag can never silently change a property's meaning.

`current` requests a coordinate from Location Services by default so it cannot accidentally select the first unrelated cache row. It emits that coordinate plus every reverse-geocoded component macOS provides: `formattedAddress`, `street`, `city`, `region`, `postalCode`, `country`, and `countryCode`. The result is stored mode `0600` under `~/Library/Caches/dev.joel.apple-weather` for five minutes; `--fresh-location` forces a new fix and `--no-locate` disables current-place detection. `NO_COLOR=1` and `--no-color` disable ANSI styling in human output.

`make install` signs the helper with the first available Apple Development identity and registers it with Launch Services. That stable identity lets macOS remember **Allow While Using** across rebuilds. No developer identity is required: installation falls back to ad-hoc signing, but because an ad-hoc app's identity includes its changing code hash, macOS may ask for Location permission again after a rebuild.

## Live refresh and saved places

Weather.app has no CLI executable. For live data, `apple-weather` runs its small WeatherKit script inside Apple's unmodified, signed `xcrun swift` development host. The script calls `WeatherService`, which talks to the system Weather services directly; it does not launch Weather.app or use the `weather://` URL.

The app's read-only cache is still valuable because it provides the saved-place list, friendly location identity, and app-only cached fields. Each location carries its own `fetchedAt` and `expiresAt`, and `--cached` reads those snapshots immediately without starting the Swift host or making a network request.

A normal standalone WeatherKit executable requires Apple's provisioned WeatherKit capability. This project instead executes source inside the Apple-signed Swift interpreter already shipped with Xcode or Command Line Tools. It does not alter that host, forge a signature, copy an entitlement, extract credentials, or impersonate Weather.app. This development-host behavior is unsupported and could change in a future Apple toolchain release.

## Automator

Classic Automator on macOS 26 does not ship a Weather action; Weather actions live in Shortcuts. The included **Show Weather** Quick Action uses Automator's built-in **Run Shell Script** action to call the CLI directly:

```bash
make install-automator
```

It then appears in Services/Quick Actions and displays `apple-weather current`. The workflow searches `~/.local/bin`, `/opt/homebrew/bin`, and `/usr/local/bin` because Automator does not inherit an interactive shell's `PATH`.

For your own workflow, use:

```bash
$HOME/.local/bin/apple-weather all --cached
```

## Architecture

```text
apple-weather
├── Apple-signed Swift host
│   └── WeatherKit / weatherd live request
├── typed, read-only SQLite cache repository
│   └── WeatherKit v2 FlatBuffer decoder
├── schema-v4 Codable JSON models
├── optional Core Location helper app
└── optional Shortcuts bridge for arbitrary place search
```

SQL is kept in named `.sql` resources instead of inline strings. An ORM would add a write-oriented abstraction without helping the two read-only system-cache queries, so the project uses a small typed repository around SQLite's C API.

For the complete diagram, CFURL cache layout, FlatBuffer/vtable decoding process, refresh lifecycle, and security boundary, see [`Documentation/HOW_IT_WORKS.md`](Documentation/HOW_IT_WORKS.md).

## Icon assets

The shipped icon intentionally has transparent corners and no baked outer drop shadow; macOS owns the final mask, material, and presentation shadow. The cloud/sun artwork is sized to the platform safe area and retains its luminous gradient rim at Finder and Dock sizes.

- [`Assets/weather-glass.svg`](Assets/weather-glass.svg) is the flattened source.
- [`Assets/IconLayers`](Assets/IconLayers) contains separate full-canvas background, sun, and cloud layers for Icon Composer/Liquid Glass authoring.
- [`Assets/apple-weather.icns`](Assets/apple-weather.icns) is the reproducible legacy app resource used by the installed helper.

Rebuild every standard and Retina representation:

```bash
brew install librsvg
make icons
```

The generated `.icns` contains 16, 32, 128, 256, 512, and 1024 px representations (`@2x` where applicable). Its colors and transparency are designed to work in both light and dark appearances; the system supplies the external shadow.

## Development

```bash
mise install
make             # command menu
make check       # strict swift-format lint + parallel Swift Testing suite
make build       # optimized release build
make icons       # regenerate ICNS
make install     # install binary, resources, and location helper
```

Tests use Swift Testing's suites, parameterized tests, and `#expect`. Live Weather is not required by the unit suite; FlatBuffer fixtures are constructed in memory.

To rebuild the optional bridge after editing [`Shortcuts/apple-weather-cli.cherri`](Shortcuts/apple-weather-cli.cherri):

```bash
make shortcut
make check
```

Generated Cherri intermediates are removed by the target and are not committed.

## License

[MIT](LICENSE) © 2026 joelthecoder.
