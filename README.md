<p align="center">
  <img src="Assets/weather-glass.svg" width="180" alt="Weather CLI icon">
</p>

# apple-weather

Native Apple Weather in the terminal, with no API key, developer account, or third-party weather provider.

```console
$ apple-weather
Rainford, Ontario
☁︎ Mostly Cloudy  18°C
Feels 17°C  H 21°C  L 11°C
Rain 20%  •  Wind 13 km/h  •  Humidity 54%  •  UV 3
```

The executable is named `apple-weather`. Human-readable output is automatic in a terminal; stdout becomes compact JSON when redirected so scripts, agents, and LLM tools get structured data by default. The explicit name avoids Homebrew's existing `weather` binaries from the `bash-snippets` and `expect` formulae.

## Requirements

### To run

- macOS 13 Ventura or newer. Development and verification currently use macOS 26 and Apple Silicon.
- The built-in Weather and Shortcuts apps.
- Network access for fresh weather data.
- Location permission for Shortcuts when using Current Location. A named city or address does not require current-location access.

No Apple Developer Program membership, WeatherKit entitlement, REST key, JWT, or account with another weather service is required.

### To build

- [mise](https://mise.jdx.dev/) to install and select the pinned toolchain.
- Xcode Command Line Tools or Xcode, providing the macOS SDK.
- Swift 6.3.3. `mise install` installs the exact version from [`.mise.toml`](.mise.toml).

The package uses Swift 6 language mode, strict concurrency checking, Swift Package Manager, [swift-argument-parser 1.8.2](https://github.com/apple/swift-argument-parser), and the toolchain-native [Swift Testing](https://github.com/swiftlang/swift-testing) framework.

[Cherri 2.3.0](https://github.com/electrikmilk/cherri) is optional and maintainer-only. It is needed solely to rebuild the signed Shortcut bridge; ordinary builds and installs do not require it.

## Install

```bash
mise install
make install
apple-weather setup
```

`apple-weather setup` opens the bundled, signed **Apple Weather CLI** shortcut. Select **Add Shortcut**, allow location access if requested, then verify the bridge:

```bash
apple-weather doctor
apple-weather
```

The default install directory is `~/.local/bin`, which should be on `PATH`. Override it when needed:

```bash
make install INSTALL_DIR=/usr/local/bin
```

Run plain `make` to see the full command menu.

## Usage

```bash
# Current location, human output in a terminal
apple-weather

# Resolve a city or address through Apple's native action
apple-weather "Tokyo"
apple-weather "Sunmere, ON"

# JSON explicitly
apple-weather --format json
apple-weather "New York" --json

# Human output even when redirected
apple-weather --format text > forecast.txt

# JSON is automatic because stdout is a pipe
apple-weather | jq -r '.temperature'
```

The JSON contract is versioned and intentionally keeps Apple's localized measurements intact:

```json
{"condition":"Mostly Cloudy","feelsLike":"17°C","high":"21°C","humidity":"54%","location":"Rainford, Ontario","low":"11°C","precipitationChance":"20%","schema":1,"source":"Apple Weather","temperature":"18°C","uvIndex":"3","windSpeed":"13 km/h"}
```

Temperature and measurement units follow the Mac's Weather settings. `NO_COLOR=1` and `--no-color` disable ANSI styling.

## Automator

Install the included **Show Weather** Quick Action:

```bash
make install-automator
```

It appears in the macOS Services/Quick Actions menu and displays the current forecast using the installed CLI. The workflow searches the standard install paths `~/.local/bin`, `/opt/homebrew/bin`, and `/usr/local/bin` because Automator does not inherit an interactive shell's `PATH`.

For custom Automator workflows, add **Run Shell Script** and call:

```bash
$HOME/.local/bin/apple-weather --format json
```

## How it works

```text
apple-weather → /usr/bin/shortcuts → Apple Weather CLI shortcut
        → built-in Get Current Weather action → Apple Weather service
```

Apple's public Swift WeatherKit API is not a keyless CLI interface: it requires the restricted `com.apple.developer.weatherkit` entitlement and a provisioned app identity. The executables and XPC services inside `/System/Applications/Weather.app` are likewise protected by Apple-only entitlements and do not expose a CLI mode.

This project therefore uses the supported Shortcuts command-line runner and Apple's built-in Weather action. It does not scrape the Weather app's cache, extract tokens, call an undocumented HTTP endpoint, or weaken system security. The tradeoff is a one-time Shortcut import.

See Apple's documentation for [running shortcuts from the command line](https://support.apple.com/guide/shortcuts-mac/apd455c82f02/mac) and the [WeatherKit entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.weatherkit).

## Development

```bash
mise install
make check       # strict format lint + parallel tests
make build       # optimized release binary
make format      # apply swift-format
```

Tests use Swift Testing's `@Suite`, parameterized `@Test`, and `#expect` APIs. They cover the versioned bridge protocol, output rendering, exact Shortcut invocation, custom-location transport, cleanup, and actionable failures without making live weather requests.

To regenerate the bridge after editing [`Shortcuts/AppleWeatherCLI.cherri`](Shortcuts/AppleWeatherCLI.cherri):

```bash
make shortcut
make check
```

`make shortcut` requires Cherri and uses Apple's `shortcuts sign --mode anyone` path, which sends a copy of the shortcut to Apple for validation. Generated intermediate Cherri files are ignored and removed; only the small source file and signed embedded artifact are maintained.
