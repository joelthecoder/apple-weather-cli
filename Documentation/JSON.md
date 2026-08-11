# JSON and MCP reference

This document is the property catalog for `apple-weather` 0.6.x. All rich commands emit `schemaVersion: 3`; the optional Shortcuts search bridge emits the smaller legacy `schema: 1` result.

The bundled [JSON Schema](../Sources/WeatherCLI/Resources/schema-v3.json) can be printed without reading weather data:

```bash
apple-weather schema > schema-v3.json
```

Schema v3 adds the required `WeatherArtwork.emoji` fallback. The immutable [schema-v2 contract](../Sources/WeatherCLI/Resources/schema-v2.json) remains in the repository for consumers pinned to 0.3.x; `apple-weather schema` always prints the current contract.

## Command shapes

| Command | Default machine-readable shape | Typical size | Use case |
|---|---|---:|---|
| `apple-weather` | `WeatherDetailDocument` for the current cached place | small | Default LLM/tool call |
| `apple-weather current` | `WeatherDetailDocument` | small | Explicit current conditions |
| `apple-weather locations` | `WeatherLocationIndexDocument` | very small | Discover valid names and IDs |
| `apple-weather show PLACE` | `WeatherDetailDocument` | small/bounded | One cached place |
| `apple-weather [current\|show] --include SECTIONS` | `WeatherSelectionDocument` | sparse/bounded | Exact section projection |
| `apple-weather all` | `WeatherSummaryDocument` | medium | Compare all watched places |
| `apple-weather all --jsonl` | one `WeatherLocationSummary` per line | streamable | Pipelines and ingestion |
| `apple-weather ... --full` | `RichWeatherDocument` | potentially huge | Lossless export |
| `apple-weather forecast PLACE` | `WeatherReport` (`schema: 1`) | very small | Uncached city/address |
| `apple-weather at 'LAT, LON'` | `WeatherReport` (`schema: 1`) | very small | Uncached coordinate |
| `apple-weather location` | `PreciseLocation` | very small/private | Opt-in device location |

Dates use ISO 8601 UTC strings. Optional Swift values are omitted when unavailable. Measurements use the unit named in the property; rich JSON never depends on the Mac's display-unit preference or `--units`. The `--units auto|metric|imperial` option affects human-readable text only. When omitted it defaults to `auto`, which follows the Mac's Language & Region measurement system.

## Common envelope

Every schema-3 document has:

| Property | Type | Meaning |
|---|---|---|
| `schemaVersion` | integer | Always `3` for rich/cache output. |
| `generatedAt` | date | When the CLI produced the projection. |
| `source` | `RichWeatherSource` | Provenance and refresh metadata. |

### `RichWeatherSource`

| Property | Type | Meaning |
|---|---|---|
| `name` | string | `Apple Weather`. |
| `transport` | string | `Weather.app local cache`. |
| `isPrivateImplementation` | boolean | Always `true`; warns consumers that Apple's storage format is undocumented. |
| `refresh` | `RichWeatherRefresh?` | Omitted when no refresh decision was attached. |

### `RichWeatherRefresh`

| Property | Type | Meaning |
|---|---|---|
| `requestedAt` | date | Refresh request time. |
| `completedAt` | date | Refresh wait completion time. |
| `outcome` | enum | `cacheAlreadyFresh`, `updated`, `timedOut`, or `skipped`. |

## Compact documents

### `WeatherLocationIndexDocument`

Adds `locations: WeatherLocationIndexEntry[]` to the common envelope.

### `WeatherLocationIndexEntry`

| Property | Type | Meaning |
|---|---|---|
| `id` | string | Stable rounded-coordinate selector, for example `49.260,-123.114`. |
| `name` | string? | Localized primary place name. |
| `secondaryName` | string? | Localized region/context. |
| `latitude` | number | Cached rounded latitude. |
| `longitude` | number | Cached rounded longitude. |
| `timeZone` | string? | IANA time-zone identifier. |
| `isCurrentLocation` | boolean? | Present after an opt-in precise-location match. |
| `fetchedAt` | date? | Provider payload read time. |
| `expiresAt` | date? | Provider payload expiry time. |
| `hasCurrentConditions` | boolean | Whether current conditions decoded successfully. |
| `alertCount` | integer | Number of decoded alert records. |

### `WeatherSummaryDocument`

Adds `locations: WeatherLocationSummary[]` to the common envelope.

### `WeatherDetailDocument`

| Property | Type | Meaning |
|---|---|---|
| `location` | `WeatherLocationSummary` | Compact current/today summary. |
| `hourly` | `RichHourlyForecast[]` | At most `--hourly N` items; empty by default. |
| `daily` | `RichDailyForecast[]` | At most `--daily N` items; empty by default. |
| `nextHour` | `RichMinuteForecast[]` | At most `--minutes N` items; empty by default. |
| `alerts` | `RichWeatherAlert[]` | Complete alerts when `--alerts` is supplied; empty by default. |

### `WeatherSelectionDocument`

Supplying `--include` replaces the normal detail projection with a sparse selection document. The common envelope and stable `id` are always present. Every other property is omitted unless requested or implied by a count/detail flag.

| Property | Type | Included by |
|---|---|---|
| `id` | string | Always; stable rounded-coordinate selector. |
| `location` | `RichLocation?` | `--include location` |
| `current` | `WeatherCurrentSummary?` | `--include current` |
| `today` | `WeatherDaySummary?` | `--include today` |
| `airQuality` | `WeatherAirQualitySummary?` | `--include air-quality` |
| `alerts` | `WeatherAlertSummary[]?` | `--include alerts` |
| `alertDetails` | `RichWeatherAlert[]?` | `--include alert-details` or `--alerts` |
| `hourly` | `RichHourlyForecast[]?` | `--include hourly` or `--hourly N` |
| `daily` | `RichDailyForecast[]?` | `--include daily` or `--daily N` |
| `nextHour` | `RichMinuteForecast[]?` | `--include next-hour` or `--minutes N` |

When a forecast section is named without an explicit count, the CLI returns 6 hourly, 3 daily, or 12 next-hour records. Explicit counts replace those defaults. Unrequested properties are absent, not `null`. `--include` is incompatible with `--format text` and `--full`; omitting it preserves the standard `WeatherDetailDocument` contract.

### `WeatherLocationSummary`

| Property | Type | Meaning |
|---|---|---|
| `id` | string | Rounded-coordinate selector. |
| `location` | `RichLocation` | Place identity and coordinates. |
| `fetchedAt` | date? | Payload read time. |
| `expiresAt` | date? | Payload expiry time. |
| `current` | `WeatherCurrentSummary?` | Compact current conditions. |
| `today` | `WeatherDaySummary?` | Compact first daily forecast. |
| `airQuality` | `WeatherAirQualitySummary?` | Compact AQ reading. |
| `alerts` | `WeatherAlertSummary[]` | Compact active alert descriptions. |

### `WeatherCurrentSummary`

| Property | Type |
|---|---|
| `asOf` | date |
| `condition` | `WeatherCode` |
| `temperatureCelsius` | number |
| `feelsLikeCelsius` | number |
| `humidityPercent` | integer |
| `uvIndex` | integer |
| `windSpeedMetersPerSecond` | number |
| `windGustMetersPerSecond` | number |
| `precipitationIntensityMillimetersPerHour` | number |

### `WeatherDaySummary`

| Property | Type |
|---|---|
| `startsAt` | date |
| `condition` | `WeatherCode` |
| `temperatureMinCelsius` | number |
| `temperatureMaxCelsius` | number |
| `precipitationChancePercent` | integer |
| `precipitationAmountMillimeters` | number |
| `snowfallAmountMillimeters` | number |
| `sunrise` | date? |
| `sunset` | date? |

### `WeatherAirQualitySummary`

| Property | Type |
|---|---|
| `index` | integer |
| `scale` | string? |
| `categoryIndex` | integer |
| `primaryPollutant` | `CodedValue` |

### `WeatherAlertSummary`

| Property | Type |
|---|---|
| `id` | string? |
| `description` | string? |
| `source` | string? |
| `severity` | `CodedValue` |
| `significance` | `CodedValue` |
| `effectiveAt` | date |
| `expiresAt` | date |
| `detailsURL` | URL string? |

## Full document

`RichWeatherDocument` adds `locations: RichLocationWeather[]` to the common envelope. Use `--full` deliberately: twelve locations can exceed two megabytes.

### `RichLocationWeather`

| Property | Type |
|---|---|
| `location` | `RichLocation` |
| `fetchedAt` | date? |
| `expiresAt` | date? |
| `current` | `RichCurrentConditions?` |
| `airQuality` | `RichAirQuality?` |
| `alerts` | `RichWeatherAlert[]` |
| `hourly` | `RichHourlyForecast[]` |
| `daily` | `RichDailyForecast[]` |
| `nextHour` | `RichMinuteForecast[]` |
| `dataNotice` | `RichDataNotice?` |

### `RichLocation`

| Property | Type | Meaning |
|---|---|---|
| `name` | string? | Primary localized place name. |
| `secondaryName` | string? | Region/context name. |
| `formattedAddress` | string? | Exact address; only added through opt-in Core Location. |
| `countryCode` | string? | ISO country code. |
| `timeZone` | string? | IANA time zone. |
| `latitude` | number | Forecast coordinate. |
| `longitude` | number | Forecast coordinate. |
| `isCurrentLocation` | boolean? | Precise-location match result. |

### `RichCurrentConditions`

| Property | Type |
|---|---|
| `asOf` | date |
| `condition` | `WeatherCode` |
| `daylight` | boolean |
| `temperatureCelsius` | number |
| `feelsLikeCelsius` | number |
| `dewPointCelsius` | number |
| `humidityPercent` | integer |
| `cloudCoverPercent` | integer |
| `cloudCoverLowAltitudePercent` | integer |
| `cloudCoverMidAltitudePercent` | integer |
| `cloudCoverHighAltitudePercent` | integer |
| `uvIndex` | integer |
| `pressureMillibars` | number |
| `pressureTrend` | `CodedValue` |
| `visibilityMeters` | number |
| `windDirectionDegrees` | integer |
| `windSpeedMetersPerSecond` | number |
| `windGustMetersPerSecond` | number |
| `precipitationIntensityMillimetersPerHour` | number |
| `precipitationAmountPastHourMillimeters` | number |
| `precipitationAmountPast6HoursMillimeters` | number |
| `precipitationAmountPast24HoursMillimeters` | number |
| `precipitationAmountNextHourMillimeters` | number |
| `precipitationAmountNext6HoursMillimeters` | number |
| `precipitationAmountNext24HoursMillimeters` | number |
| `snowfallAmountPastHourMillimeters` | number |
| `snowfallAmountPast6HoursMillimeters` | number |
| `snowfallAmountPast24HoursMillimeters` | number |
| `snowfallAmountNextHourMillimeters` | number |
| `snowfallAmountNext6HoursMillimeters` | number |
| `snowfallAmountNext24HoursMillimeters` | number |

### `RichAirQuality`

| Property | Type |
|---|---|
| `index` | integer |
| `scale` | string? |
| `categoryIndex` | integer |
| `isSignificant` | boolean |
| `primaryPollutant` | `CodedValue` |
| `previousDayComparison` | `CodedValue` |
| `pollutants` | `RichPollutant[]` |

### `RichPollutant`

| Property | Type |
|---|---|
| `pollutant` | `CodedValue` |
| `amount` | number |
| `unit` | `CodedValue` |

### `RichWeatherAlert`

| Property | Type |
|---|---|
| `id` | string? |
| `areaName` | string? |
| `area` | string? |
| `description` | string? |
| `phenomenon` | string? |
| `source` | string? |
| `eventSource` | string? |
| `countryCode` | string? |
| `detailsURL` | URL string? |
| `attributionURL` | URL string? |
| `effectiveAt` | date |
| `expiresAt` | date |
| `issuedAt` | date |
| `eventStartsAt` | date? |
| `eventEndsAt` | date? |
| `severity` | `CodedValue` |
| `significance` | `CodedValue` |
| `urgency` | `CodedValue` |
| `certainty` | `CodedValue` |
| `importance` | `CodedValue` |
| `messages` | `RichLocalizedMessage[]` |

### `RichLocalizedMessage`

| Property | Type |
|---|---|
| `language` | string? |
| `message` | string? |

### `RichHourlyForecast`

| Property | Type |
|---|---|
| `startsAt` | date |
| `condition` | `WeatherCode` |
| `daylight` | boolean |
| `temperatureCelsius` | number |
| `feelsLikeCelsius` | number |
| `dewPointCelsius` | number |
| `humidityPercent` | integer |
| `cloudCoverPercent` | integer |
| `uvIndex` | integer |
| `visibilityMeters` | number |
| `pressureMillibars` | number |
| `windDirectionDegrees` | integer |
| `windSpeedMetersPerSecond` | number |
| `windGustMetersPerSecond` | number |
| `precipitationChancePercent` | integer |
| `precipitationType` | `CodedValue` |
| `precipitationAmountMillimeters` | number |
| `precipitationIntensityMillimetersPerHour` | number |
| `snowfallAmountMillimeters` | number |

### `RichDailyForecast`

| Property | Type |
|---|---|
| `startsAt` | date |
| `endsAt` | date |
| `condition` | `WeatherCode` |
| `temperatureMinCelsius` | number |
| `temperatureMaxCelsius` | number |
| `humidityMinPercent` | integer |
| `humidityMaxPercent` | integer |
| `precipitationChancePercent` | integer |
| `precipitationType` | `CodedValue` |
| `precipitationAmountMillimeters` | number |
| `snowfallAmountMillimeters` | number |
| `uvIndexMax` | integer |
| `windSpeedAverageMetersPerSecond` | number |
| `windSpeedMaxMetersPerSecond` | number |
| `windGustMaxMetersPerSecond` | number |
| `visibilityMinMeters` | number |
| `visibilityMaxMeters` | number |
| `sunrise` | date? |
| `sunset` | date? |
| `moonrise` | date? |
| `moonset` | date? |
| `moonPhase` | `CodedValue` |

### `RichMinuteForecast`

| Property | Type |
|---|---|
| `startsAt` | date |
| `precipitationChancePercent` | integer |
| `precipitationIntensityMillimetersPerHour` | number |

### `RichDataNotice`

| Property | Type |
|---|---|
| `id` | string? |
| `title` | string? |
| `subtitle` | string? |
| `symbolName` | string? |
| `learnMoreURL` | URL string? |

### Shared coded types

`WeatherCode` contains `code: integer`, `name: string`, and `artwork: WeatherArtwork`. `WeatherArtwork` contains `kind` (`sfSymbol`), `name` (for example `cloud.bolt.rain.fill`), `renderingMode` (`multicolor`), and a cross-platform `emoji` fallback (for example `⛈️`). Native Apple clients can render the SF Symbol; terminals, browsers, chat, and other clients can render the emoji directly. `CodedValue` contains both the numeric `code` and normalized string `name` so consumers can preserve unknown future values.

## Schema-1 search result

`forecast` and `at` return localized display values because Apple's Shortcuts action performs the lookup:

| Property | Type |
|---|---|
| `schema` | integer (`1`) |
| `source` | string (`Apple Weather`) |
| `location` | string |
| `condition` | string |
| `temperature` | string |
| `feelsLike` | string? |
| `high` | string? |
| `low` | string? |
| `humidity` | string? |
| `precipitationChance` | string? |
| `windSpeed` | string? |
| `uvIndex` | string? |

## `PreciseLocation`

| Property | Type |
|---|---|
| `latitude` | number |
| `longitude` | number |
| `altitudeMeters` | number |
| `horizontalAccuracyMeters` | number |
| `measuredAt` | date |
| `formattedAddress` | string? |
| `street` | string? |
| `city` | string? |
| `region` | string? |
| `postalCode` | string? |
| `country` | string? |
| `countryCode` | string? |

## Guidance for LLM/MCP integrations

- Call `locations --cached` once to discover stable IDs without spending context on forecasts.
- Use `show ID --cached` for a bounded default response.
- Request only the horizon needed: `--hourly 6`, `--daily 3`, or `--minutes 12`.
- Add `--alerts` only when complete alert text/metadata is needed; compact alert summaries are already present.
- Use `all --jsonl --cached` for streaming ingestion.
- Reserve `--full` for archival/debugging or an MCP resource endpoint with pagination.
- Treat stdout as the data channel and stderr as diagnostics. Successful JSON commands write no prose to stdout.
- Cache by location `id` plus `current.asOf` or `fetchedAt`, not by array position.
- Check `source.refresh.outcome` and each location's `expiresAt` before claiming data is live.
