<p align="center">
  <img src="Assets/weather-glass.svg" width="180" alt="apple-weather icon">
</p>

# apple-weather

Native Apple Weather data for scripts, agents, and the terminal. No API key, JWT, developer account, or third-party weather service.

```console
$ apple-weather current --format text
Sunmere
Cloudy  17°C
Feels 17°C  H 21°C  L 13°C
Rain 85%  •  Wind 20 km/h  •  Humidity 74%  •  UV 4
⚠︎ Yellow Watch - Severe Thunderstorm
```

The executable is deliberately named `apple-weather`. It describes the data source and avoids colliding with existing Homebrew commands named `weather`.

## What it returns

Plain `apple-weather` emits versioned JSON containing every saved place currently available to Weather.app:

- current conditions and explicit SI units;
- hourly, 10-day, and next-hour precipitation forecasts;
- severe-weather alerts, messages, sources, and detail links;
- air-quality index and individual pollutants;
- sunrise, sunset, moon data, wind, visibility, pressure, snowfall, and precipitation totals;
- location names, coordinates, time zones, cache freshness, and refresh outcome;
- an SF Symbol name for each condition, such as `cloud.bolt.rain.fill`.

```bash
apple-weather | jq '.locations[] | {
  place: .location.name,
  temperature: .current.temperatureCelsius,
  condition: .current.condition.name,
  artwork: .current.condition.artwork.name,
  alerts: [.alerts[].description]
}'
```

The top-level `schemaVersion` is currently `2`. Property names include their normalized unit (`temperatureCelsius`, `windSpeedMetersPerSecond`, and so on), dates are ISO 8601, and optional unavailable values are omitted. `source.refresh.outcome` is one of `cacheAlreadyFresh`, `updated`, `timedOut`, or `skipped`.

Apple's animated Weather backgrounds are private rendering assets, not stable payload URLs. The JSON therefore returns native multicolor SF Symbol metadata rather than inventing or scraping artwork.

## Requirements

### Runtime

- macOS 13 Ventura or newer; the cache decoder is currently verified against Weather 6.0 on macOS 26.3.
- Apple's built-in Weather app, opened at least once so its local cache exists.
- Network access when requesting a refresh.
- Location Services permission for **Apple Weather Location** only when `location`, `current --locate`, or `all --include-precise-location` is used.
- Shortcuts is optional and used only by `forecast` for arbitrary place searches.

Weather's local storage is an undocumented implementation detail and can change in a macOS update. The CLI reports `isPrivateImplementation: true` in every rich response instead of pretending this is a public contract.

### Build

- [mise](https://mise.jdx.dev/) for the pinned toolchain.
- Xcode or Xcode Command Line Tools with a macOS SDK.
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
- a small ad-hoc-signed Core Location helper under `~/.local/libexec/apple-weather`;
- the CLI's optional Shortcut import resource.

Ensure `~/.local/bin` is on `PATH`. To use another prefix:

```bash
make install INSTALL_DIR=/usr/local/bin
```

Run plain `make` for the full demo-scene command menu.

## Commands

```bash
# Rich schema-v2 JSON for all watched/cached places; refreshes in the background
apple-weather
apple-weather all --pretty

# Immediate cache read with no refresh request
apple-weather all --cached

# Human view in a terminal; JSON automatically when piped
apple-weather current
apple-weather current --format text --no-color
apple-weather current --format json --pretty

# Ask macOS for an exact current coordinate and reverse-geocoded address
apple-weather location --pretty
apple-weather all --include-precise-location --pretty

# Optional arbitrary-place search via Shortcuts
apple-weather setup
apple-weather forecast "Tokyo" --json

# Installation diagnostics
apple-weather doctor
```

Precise location is opt-in because it can expose a street address. Without that flag, the CLI only returns Weather's rounded forecast coordinates. `NO_COLOR=1` and `--no-color` disable ANSI styling in human output.

## Live refresh and saved places

Weather.app has no CLI executable. `apple-weather` asks macOS to open the registered `weather://` URL in the background (`open -gj`), waits for a fresh cache timestamp or fresh payload, then reads the newest valid response for each coordinate. Weather does not need to remain visibly open.

The background daemon may refresh saved places on different schedules, so each location carries its own `fetchedAt` and `expiresAt`. A partial refresh never drops the rest of the watch list: the repository selects the newest valid payload per coordinate across the cache.

The implementation does not forge Apple's code signature, copy private entitlements, extract credentials, or call WeatherKit as Weather.app. It reads files already owned by the signed-in macOS user.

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
├── hidden Weather refresh request
├── typed, read-only SQLite cache repository
│   └── WeatherKit v2 FlatBuffer decoder
├── schema-v2 Codable JSON models
├── optional Core Location helper app
└── optional Shortcuts bridge for arbitrary place search
```

SQL is kept in named `.sql` resources instead of inline strings. An ORM would add a write-oriented abstraction without helping the two read-only system-cache queries, so the project uses a small typed repository around SQLite's C API.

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

To rebuild the optional bridge after editing [`Shortcuts/AppleWeatherCLI.cherri`](Shortcuts/AppleWeatherCLI.cherri):

```bash
make shortcut
make check
```

Generated Cherri intermediates are removed by the target and are not committed.
