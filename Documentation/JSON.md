# JSON and MCP reference

This is the property catalog for `apple-weather` 0.8.x. Rich live and cache-backed commands emit `schemaVersion: 4`.

The exhaustive machine contract is [schema-v4](../Sources/WeatherCLI/Resources/schema-v4.json):

```bash
apple-weather schema > schema-v4.json
```

Use the [weather value guide](FIELD_GUIDE.md) to interpret units, air-quality and UV scales, alert levels, raw codes, and other non-obvious values.

Schema v4 includes complete provider metadata, per-coordinate dataset availability, self-describing regional air-quality categories, pollutant concentrations, precipitation-by-type ranges, day parts, next-hour narratives, Weather news placements, change trends, historical comparisons, and WeatherKit attribution. Immutable [schema-v2](Schemas/schema-v2.json) and [schema-v3](Schemas/schema-v3.json) files remain under `Documentation/Schemas` for pinned consumers.

Dates are ISO 8601 UTC strings. Optional values are omitted when Apple does not provide them. Rich JSON is canonical SI regardless of `--units`; unit-bearing property names are the contract.

Commands request live native WeatherKit data by default without opening Weather.app. Use `--cached` for an immediate offline read. `source.refresh.requestedAt` and `completedAt` provide before/after timestamps; live data reports `outcome: "updated"` and cache-only data reports `"skipped"`.

`current` uses Location Services by default. Its exact coordinate and available reverse-geocoded address components are returned in `location.location`. The helper result is cached for five minutes; use `--fresh-location` to bypass that cache or `--no-locate` to reuse the last saved fix without contacting Location Services.

## Command shapes

| Command | JSON shape | Intended use |
|---|---|---|
| `apple-weather` / `current` | `WeatherDetailDocument` | Small default tool call |
| `locations` | `WeatherLocationIndexDocument` | Discover names and stable coordinate IDs |
| `show PLACE` | `WeatherDetailDocument` | One cached place |
| `current/show --include ...` | `WeatherSelectionDocument` | Sparse exact sections |
| `all` | `WeatherSummaryDocument` | Compare watched places |
| `all --jsonl` | one `WeatherLocationSummary` per line | Streaming ingestion |
| any cache command with `--full` | `RichWeatherDocument` | Complete decoded cache data |
| `forecast` / `at` | `WeatherDetailDocument` | Native uncached city/coordinate lookup |
| `location` | `PreciseLocation` | Opt-in Core Location result |

Every schema-v4 document includes:

```text
schemaVersion: integer = 4
generatedAt: date
source: RichWeatherSource
```

`RichWeatherSource` has `name`, `transport`, `isPrivateImplementation`, `attribution`, and optional `refresh`. `refresh` has `requestedAt`, `completedAt`, and `outcome` (`cacheAlreadyFresh`, `updated`, `timedOut`, or `skipped`). `attribution` contains `serviceName`, `legalPageURL`, and the optional WeatherKit light, dark, and square mark URLs.

## Compact documents

`WeatherLocationIndexDocument.locations[]`:

```text
id: string                         name: string?
secondaryName: string?             latitude: number
longitude: number                  timeZone: string?
isCurrentLocation: boolean?        fetchedAt: date?
expiresAt: date?                   hasCurrentConditions: boolean
alertCount: integer
```

`WeatherDetailDocument` contains `location: WeatherLocationSummary`, bounded `hourly`, `daily`, and `nextHour` arrays, plus full `alerts` only when requested. `WeatherSummaryDocument` contains `locations: WeatherLocationSummary[]`.

`WeatherSelectionDocument` always contains the envelope and stable `id`; it can optionally contain `location`, `current`, `today`, `airQuality`, `alerts`, `alertDetails`, `hourly`, `daily`, and `nextHour`. Unrequested properties are absent. Default section bounds are 6 hourly, 3 daily, and 12 minute records.

`WeatherLocationSummary`:

```text
id: string                         location: RichLocation
fetchedAt: date?                   expiresAt: date?
availability: RichWeatherAvailability?
current: WeatherCurrentSummary?    today: WeatherDaySummary?
airQuality: WeatherAirQualitySummary?
alerts: WeatherAlertSummary[]
```

`WeatherCurrentSummary` contains `asOf`, `condition`, `temperatureCelsius`, `feelsLikeCelsius`, `humidityPercent`, `uvIndex`, `windSpeedMetersPerSecond`, `windGustMetersPerSecond`, and `precipitationIntensityMillimetersPerHour`.

`WeatherDaySummary` contains `startsAt`, `condition`, `temperatureMinCelsius`, `temperatureMaxCelsius`, `precipitationChancePercent`, `precipitationAmountMillimeters`, `snowfallAmountMillimeters`, and optional `sunrise`/`sunset`.

`RichWeatherAvailability` has `airQuality`, `alerts`, and `nextHour`; each is `available`, `temporarilyUnavailable`, `unsupported`, or `unknown`.

`WeatherAirQualitySummary` contains the index, scale label/identifier/name/range, current category and recommendation, primary pollutant, measured pollutant concentrations, provider/link attribution, and measurement/expiration dates. `WeatherAlertSummary` contains optional `id`, `description`, `source`, and `detailsURL`, plus `severity`, `significance`, `effectiveAt`, and `expiresAt`.

## Full document

`RichWeatherDocument.locations[]` is `RichLocationWeather`:

```text
location: RichLocation             fetchedAt: date?
expiresAt: date?                   datasetMetadata: RichDatasetMetadata
availability: RichWeatherAvailability?
current: RichCurrentConditions?    airQuality: RichAirQuality?
alertDetailsURL: string?           alerts: RichWeatherAlert[]
hourly: RichHourlyForecast[]       daily: RichDailyForecast[]
nextHour: RichNextHourForecast?    news: RichNewsPlacement[]
weatherChanges: RichWeatherChanges?
historicalComparisons: RichHistoricalComparison[]
dataNotice: RichDataNotice?
```

### Identity and metadata

`RichLocation`:

```text
name: string?                      secondaryName: string?
formattedAddress: string?          street: string?
city: string?                      region: string?
postalCode: string?                country: string?
countryCode: string?               timeZone: string?
latitude: number                   longitude: number
isCurrentLocation: boolean?
```

`RichDatasetMetadata` has optional entries named `airQuality`, `currentWeather`, `forecastDaily`, `forecastHourly`, `forecastNextHour`, `news`, `weatherAlerts`, `weatherChanges`, `historicalComparisons`, and `locationInfo`.

Each `RichWeatherMetadata` contains:

```text
attributionURL: string?            expiresAt: date
language: string?                  latitude: number
longitude: number                  providerLogo: string?
providerName: string?              readAt: date
reportedAt: date?                  temporarilyUnavailable: boolean
sourceType: CodedValue
```

### Current conditions

`RichCurrentConditions`:

```text
asOf: date                         condition: WeatherCode
daylight: boolean                  temperatureCelsius: number
feelsLikeCelsius: number           dewPointCelsius: number
humidityPercent: integer           cloudCoverPercent: integer
cloudCoverLowAltitudePercent: integer
cloudCoverMidAltitudePercent: integer
cloudCoverHighAltitudePercent: integer
uvIndex: integer                   pressureMillibars: number
pressureTrend: CodedValue          visibilityMeters: number
windDirectionDegrees: integer      windSpeedMetersPerSecond: number
windGustMetersPerSecond: number
perceivedPrecipitationIntensityMillimetersPerHour: number
precipitationIntensityMillimetersPerHour: number
precipitationAmountPastHourMillimeters: number
precipitationAmountPast6HoursMillimeters: number
precipitationAmountPast24HoursMillimeters: number
precipitationAmountNextHourMillimeters: number
precipitationAmountNext6HoursMillimeters: number
precipitationAmountNext24HoursMillimeters: number
snowfallAmountPastHourMillimeters: number
snowfallAmountPast6HoursMillimeters: number
snowfallAmountPast24HoursMillimeters: number
snowfallAmountNextHourMillimeters: number
snowfallAmountNext6HoursMillimeters: number
snowfallAmountNext24HoursMillimeters: number
precipitationByTypePastHour: RichPrecipitationRange[]
precipitationByTypePast6Hours: RichPrecipitationRange[]
precipitationByTypePast24Hours: RichPrecipitationRange[]
precipitationByTypeNextHour: RichPrecipitationRange[]
precipitationByTypeNext6Hours: RichPrecipitationRange[]
precipitationByTypeNext24Hours: RichPrecipitationRange[]
```

`RichPrecipitationRange` contains `precipitationType`, `expectedMillimeters`, `expectedSnowMillimeters`, `minimumSnowMillimeters`, and `maximumSnowMillimeters`.

### Air quality and alerts

`RichAirQuality` contains `index`, optional `scale`, `categoryIndex`, `isSignificant`, `primaryPollutant`, `previousDayComparison`, `pollutants`, `scaleDetails`, `category`, provider/link attribution, and measurement/expiration dates. `scaleDetails` includes the provider identifier, display names, min/max, whether it is numerical, and every `RichAirQualityCategory`; each category carries its range, label, recommendation, color, and symbol. Each pollutant has `pollutant`, `amount`, and `unit`.

`RichWeatherAlert`:

```text
id: string?                        areaID: string?
areaName: string?                  attributionURL: string?
description: string?               eventToken: string?
phenomenon: string?                source: string?
eventSource: string?               countryCode: string?
detailsURL: string?                effectiveAt: date
expiresAt: date                    issuedAt: date
eventStartsAt: date?               eventEndsAt: date?
severity: CodedValue               significance: CodedValue
urgency: CodedValue                certainty: CodedValue
importance: CodedValue             responses: CodedValue[]
area: string?                      eventTexts: RichLocalizedMessage[]
```

`RichLocalizedMessage` contains optional `language` and `message`.

### Hourly, daily, and day-part forecasts

`RichHourlyForecast`:

```text
startsAt: date                     condition: WeatherCode
daylight: boolean                  temperatureCelsius: number
feelsLikeCelsius: number           dewPointCelsius: number
humidityPercent: integer           cloudCoverPercent: integer
cloudCoverLowAltitudePercent: integer
cloudCoverMidAltitudePercent: integer
cloudCoverHighAltitudePercent: integer
uvIndex: integer                   visibilityMeters: number
pressureMillibars: number          pressureTrend: CodedValue
windDirectionDegrees: integer      windSpeedMetersPerSecond: number
windGustMetersPerSecond: number    precipitationChancePercent: integer
precipitationType: CodedValue      precipitationAmountMillimeters: number
precipitationIntensityMillimetersPerHour: number
perceivedPrecipitationIntensityMillimetersPerHour: number
snowfallAmountMillimeters: number
snowfallIntensityMillimetersPerHour: number
```

`RichDailyForecast`:

```text
startsAt: date                     endsAt: date
condition: WeatherCode             temperatureMinCelsius: number
temperatureMaxCelsius: number      humidityMinPercent: integer
humidityMaxPercent: integer        precipitationChancePercent: integer
precipitationType: CodedValue      precipitationAmountMillimeters: number
precipitationByType: RichPrecipitationRange[]
snowfallAmountMillimeters: number  uvIndexMax: integer
windSpeedAverageMetersPerSecond: number
windSpeedMaxMetersPerSecond: number
windGustMaxMetersPerSecond: number visibilityMinMeters: number
visibilityMaxMeters: number        sunrise: date?
sunriseCivil: date?                sunriseNautical: date?
sunriseAstronomical: date?         sunset: date?
sunsetCivil: date?                 sunsetNautical: date?
sunsetAstronomical: date?          solarMidnight: date?
solarNoon: date?                   moonrise: date?
moonset: date?                     moonPhase: CodedValue
temperatureMaxAt: date?            temperatureMinAt: date?
daytime: RichDayPartForecast?      overnight: RichDayPartForecast?
restOfDay: RichDayPartForecast?
```

`RichDayPartForecast`:

```text
startsAt: date                     endsAt: date
condition: WeatherCode             daylight: boolean
cloudCoverPercent: integer         cloudCoverLowAltitudePercent: integer
cloudCoverMidAltitudePercent: integer
cloudCoverHighAltitudePercent: integer
humidityPercent: integer           humidityMinPercent: integer
humidityMaxPercent: integer        precipitationAmountMillimeters: number
precipitationByType: RichPrecipitationRange[]
precipitationChancePercent: integer
precipitationType: CodedValue      snowfallAmountMillimeters: number
temperatureMinCelsius: number      temperatureMaxCelsius: number
temperatureApparentMinCelsius: number
temperatureApparentMaxCelsius: number
visibilityMinMeters: number        visibilityMaxMeters: number
windDirectionDegrees: integer      windSpeedMetersPerSecond: number
windSpeedMaxMetersPerSecond: number
windGustMaxMetersPerSecond: number uvIndexMin: integer
uvIndexMax: integer
precipitationIntensityMaxMillimetersPerHour: number
perceivedPrecipitationIntensityMaxMillimetersPerHour: number
```

### Next-hour precipitation

`RichNextHourForecast` has optional `startsAt`/`endsAt`, plus `conditions`, `summaries`, and `minutes` arrays.

`RichForecastCondition` contains `startsAt`, optional `endsAt`, `forecastToken`, `parameters`, `beginCondition`, and `endCondition`. Each parameter contains `type` and `date`.

`RichForecastPeriodSummary` contains `startsAt`, optional `endsAt`, `condition`, `precipitationChancePercent`, and `precipitationIntensityMillimetersPerHour`.

`RichMinuteForecast` contains `startsAt`, `precipitationChancePercent`, `precipitationIntensityMillimetersPerHour`, and `perceivedPrecipitationIntensityMillimetersPerHour`.

### News, trends, history, and notices

`RichNewsPlacement` contains `priority`, `placement`, and `articles`. Each `RichNewsArticle` has optional `id`, `locale`, and `headlineOverride`; arrays `supportedStorefronts`, `phenomena`, and `alertIDs`; and optional `callToAction` with optional `label` and `url`.

`RichWeatherChanges` contains `forecastStartsAt`, `forecastEndsAt`, and `changes`. Each `RichTrendDeviation` has `forecastStartsAt`, `forecastEndsAt`, `maxTemperatureChange`, `minTemperatureChange`, `daytimePrecipitationChange`, and `nighttimePrecipitationChange`.

`RichHistoricalComparison` contains `condition`, `currentValue`, `baselineValue`, `deviation`, `baselineType`, and optional `baselineStartsAt`.

`RichDataNotice` has optional `id`, `title`, `subtitle`, `symbolName`, and `learnMoreURL`.

### Shared coded types

`CodedValue` always includes the decoded integer `code` and normalized `name`; unknown future values retain their code and use `unknown` as the name.

`WeatherCode` adds `artwork`:

```text
kind: "sfSymbol"                  name: string
renderingMode: "multicolor"       emoji: string
```

Native Apple clients can render the SF Symbol. Terminals, browsers, chat, and non-Apple clients can render the emoji.

`PreciseLocation` contains numeric `latitude`, `longitude`, `altitudeMeters`, `horizontalAccuracyMeters`, and `measuredAt`; optional `formattedAddress`, `street`, `city`, `region`, `postalCode`, `country`, `countryCode`, and `timeZone`.

## Guidance for LLM/MCP integrations

- Call `locations --cached` once to discover stable IDs.
- Use `show ID --cached` for a bounded default response.
- Use `--include` for exact sections and `--hourly`, `--daily`, or `--minutes` for bounded horizons.
- Add `--alerts` only when complete alert records are required; compact summaries are already present.
- Use `all --jsonl --cached` for streaming ingestion.
- Reserve `--full` for archival/debugging or a paginated MCP resource.
- Treat stdout as data and stderr as fatal diagnostics; live request timing is represented structurally and emits no prose.
- Cache by location `id` plus `current.asOf` or `fetchedAt`, never array position.
- Check `source.refresh.outcome` and `expiresAt` before describing data as live.
