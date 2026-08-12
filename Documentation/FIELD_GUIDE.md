# Weather value guide

This guide explains the numeric, scaled, and coded values in schema v4. Use [JSON.md](JSON.md) for document shapes and the [JSON Schema](../Sources/WeatherCLI/Resources/schema-v4.json) for the machine contract.

## Reading rules

1. Property names carry their canonical unit: `Celsius`, `Percent`, `Meters`, `Millimeters`, `Millibars`, or `MetersPerSecond`.
2. `CodedValue` and `WeatherCode` contain both `code` and `name`. Use `name` for meaning. `code` is the CLI's normalized integer representation and may gain new values in future releases.
3. A missing optional property means Apple did not provide it. Zero is a real value and does not mean missing.
4. Dates are ISO 8601 UTC. Interpret forecast periods in `location.timeZone` when presenting local time.
5. Forecast values are modeled estimates. A current value is not necessarily a literal station observation.

## Measurement index

| Property pattern | Unit or range | Meaning |
|---|---:|---|
| `temperature*Celsius`, `dewPointCelsius` | °C | Air, apparent, minimum, maximum, or dew-point temperature. Dew point is the temperature at which relative humidity reaches 100%. |
| `humidity*Percent`, `cloudCover*Percent` | 0–100 | Relative humidity or fraction of sky covered. Low/mid/high cloud fields describe separate altitude bands and need not sum to total cloud cover. |
| `precipitationChancePercent` | 0–100 | Probability that precipitation occurs during the represented period; not amount or intensity. |
| `precipitation*Millimeters` | mm | Accumulated or expected precipitation depth over the period named by the property. |
| `snowfall*Millimeters` | mm | Accumulated or expected snow depth. Minimum/maximum fields form the provider's forecast range. |
| `*IntensityMillimetersPerHour` | mm/h | Instantaneous or maximum precipitation rate. `perceivedPrecipitationIntensity` is the provider's apparent rate; it is not a probability. |
| `wind*MetersPerSecond` | m/s | Sustained, average, maximum, or gust speed. Multiply by `3.6` for km/h or `2.23694` for mph. |
| `windDirectionDegrees` | 0–359° | Direction the wind comes from, clockwise from true north: `0` north, `90` east, `180` south, `270` west. |
| `pressureMillibars` | mbar | Sea-level atmospheric pressure. One millibar equals one hectopascal; use `pressureTrend.name` to tell whether it is rising, falling, or steady. |
| `visibility*Meters` | m | Distance at which terrain can be seen. Min/max fields cover a forecast period. |
| `latitude` / `longitude` | degrees | Latitude is `-90…90`; longitude is `-180…180`. Negative latitude is south and negative longitude is west. |
| `altitudeMeters` | m | Core Location altitude above its reference surface. |
| `horizontalAccuracyMeters` | m | Estimated radius of horizontal location uncertainty; smaller is more precise. |
| `alertCount` | integer ≥ 0 | Number of active alert summaries attached to the location. |
| `priority` | provider rank | Ordering hint for Weather news placement, not a weather severity score. Preserve the returned array order. |
| `schemaVersion` | `4` | Version of this repository's JSON contract, not a WeatherKit API version. |

`expectedMillimeters` is the expected precipitation amount. `expectedSnowMillimeters`, `minimumSnowMillimeters`, and `maximumSnowMillimeters` describe snow separately. Past/next-hour, 6-hour, and 24-hour suffixes state the accumulation window explicitly.

## UV index

| UV index | Exposure category |
|---:|---|
| 0–2 | Low |
| 3–5 | Moderate |
| 6–7 | High |
| 8–10 | Very high |
| 11+ | Extreme |

`uvIndexMin` and `uvIndexMax` are the minimum and maximum for the represented period. A higher number means greater potential exposure; it is not a percentage.

## Air quality

Always interpret `airQuality.index` with its returned regional scale. A value of `5` on Canada's AQHI is not equivalent to `5` on the U.S. AQI.

Compact output is self-describing: `scaleName`, `scaleIdentifier`, `scaleMinimumIndex`, `scaleMaximumIndex`, and `category.name` explain the current value. Full output adds `scaleDetails.categories`, including every category's inclusive min/max, display name, recommendation, color, and symbol. Treat these returned fields as authoritative because the scale can vary by coordinate and provider.

Regional scales confirmed across the live city matrix include:

| Short name | Returned scale | Range |
|---|---|---:|
| `AQHI` | Canada (AQHI) | 1–11 (`11` represents 10+) |
| `AQI` | United States (AQI) | 0–500 |
| `DAQI` | United Kingdom (DAQI) | 1–10 |
| `IQA` | France (IQA) | 1–6 |
| `ICARS` | Mexico (ICARS) | 0–201 |
| `NAQI` | India (NAQI) | 0–500 |
| `PSI` | Singapore (PSI) | 0–500 |
| `CAI` | South Korea (CAI) | 0–500 |
| `AQI` | China (AQI) | 0–500 |

This list is descriptive, not a hard-coded contract. WeatherKit can return another scale, use a scale outside its home country, or mark air quality unsupported. Read the response rather than inferring the scale from `countryCode`.

The 2026-08-12 coverage check used 15 major cities. Calgary returned AQHI; New York and Tokyo returned the U.S. AQI; London returned DAQI; Paris returned IQA; Mexico City returned ICARS; Delhi returned NAQI; Singapore returned PSI; Seoul returned CAI; and Beijing returned China's AQI. Sydney, São Paulo, Cairo, Johannesburg, and Dubai returned no air-quality object during that check. All 15 retained the same normalized response shape; the differences were dataset status, regional scale, provider, category text, primary-pollutant presence, and pollutant count. Availability is live state and can change between requests.

### Canadian AQHI

| `scale` | Index | Health-risk category |
|---|---:|---|
| `AQHI` | 1–3 | Low |
| `AQHI` | 4–6 | Moderate |
| `AQHI` | 7–10 | High |
| `AQHI` | Above 10 | Very high |

### U.S. AQI

Apple may return a regional scale label rather than exactly `AQI`; use the supplied label and provider attribution.

| Index | AirNow/EPA category |
|---:|---|
| 0–50 | Good |
| 51–100 | Moderate |
| 101–150 | Unhealthy for sensitive groups |
| 151–200 | Unhealthy |
| 201–300 | Very unhealthy |
| 301+ | Hazardous |

Other air-quality fields:

- `categoryIndex` is the ordinal category selected by the returned regional scale. It is not another AQI score and should not be compared across scales.
- `isSignificant` is WeatherKit's flag that the air-quality result is significant enough to highlight.
- `primaryPollutant.name` identifies the pollutant driving the index.
- `pollutants[].amount` has no safe standalone interpretation; always read it with `pollutants[].unit.name`.
- `partsPerBillion` is a gas concentration; `microgramsPerCubicMeter` is a particulate mass concentration.
- `providerName` and `learnMoreURL` identify the air-quality data provider separately from the document-level Apple Weather attribution.
- `measuredAt` is the air-quality measurement/model time; air-quality `expiresAt` is that dataset's validity boundary.
- `previousDayComparison.name` is `unknown`, `muchWorse`, `worse`, `same`, `better`, or `muchBetter`.

Primary-pollutant codes currently decoded by the CLI:

| Code | Name | Meaning |
|---:|---|---|
| 0 | `notAvailable` | No pollutant identified |
| 1 | `c6h6` | Benzene |
| 2 | `nh3` | Ammonia |
| 3 | `nmhc` | Non-methane hydrocarbons |
| 4 | `no` | Nitric oxide |
| 5 | `no2` | Nitrogen dioxide |
| 6 | `nox` | Nitrogen oxides |
| 7 | `ozone` | Ground-level ozone |
| 8 / 13 | `pm25` / `pm2point5` | Fine particulate matter, PM2.5 |
| 9 | `so2` | Sulfur dioxide |
| 10 | `pm10` | Particulate matter, PM10 |
| 11 | `co` | Carbon monoxide |
| 12 | `trs` | Total reduced sulfur |

## Alerts

Alert fields describe different dimensions. A warning can be urgent but not certain, or severe but apply later.

### Severity

| Name | Meaning |
|---|---|
| `extreme` | Extraordinary threat to life or property |
| `severe` | Significant threat |
| `moderate` | Possible threat |
| `minor` | Minimal or no known threat |
| `unknown` | Source did not classify it |

### Urgency and certainty

| Field | Names and meaning |
|---|---|
| `urgency` | `immediate` now; `expected` within about an hour; `future` later; `past` no longer requires action; `unknown` unclassified |
| `certainty` | `observed` occurring/occurred; `likely` greater than 50%; `possible` less than 50%; `unlikely` near 0%; `unknown` unclassified |
| `importance` | `low`, `normal`, or `high`, the provider's display-priority classification |
| `significance` | Product kind such as `watch`, `warning`, `advisory`, `statement`, or `emergency`; it is not a numeric intensity scale |

`responses[].name` is the reporting agency's recommended action: `none`, `shelter`, `evacuate`, `prepare`, `execute`, `avoid`, `monitor`, `assess`, or `allClear`. Always prefer the official alert text and `detailsURL` over constructing safety advice from codes.

Native live WeatherKit exposes fewer alert dimensions than a full cached alert. Fields unavailable through that route are normalized to `unknown`; that does not mean the issuing agency judged the alert unknown.

## Common coded values

The following tables document the current code/name pairs. Consumers should still branch on `name` so future additions do not silently change meaning.

### Weather conditions

```text
 0 clear                     17 hurricane
 1 blizzard                  18 isolatedThunderstorms
 2 blowingDust               19 mostlyClear
 3 blowingSnow               20 mostlyCloudy
 4 breezy                    21 partlyCloudy
 5 cloudy                    22 rain
 6 drizzle                   23 scatteredThunderstorms
 7 flurries                  24 sleet
 8 foggy                     25 smoky
 9 freezingDrizzle           26 snow
10 freezingRain              27 strongStorms
11 frigid                    28 sunFlurries
12 hail                      29 sunShowers
13 haze                      30 thunderstorms
14 heavyRain                 31 tropicalStorm
15 heavySnow                 32 windy
16 hot                       33 wintryMix
```

### Other weather codes

| Field | Code → name |
|---|---|
| `precipitationType` | `0 clear`, `1 rain`, `2 snow`, `3 sleet`, `4 hail`, `5 precipitation` (type unknown), `6 mixed`, `7 none` |
| `pressureTrend` | `0 rising`, `1 falling`, `2 steady` |
| `moonPhase` | `0 new`, `1 waxingCrescent`, `2 firstQuarter`, `3 waxingGibbous`, `4 full`, `5 waningGibbous`, `6 thirdQuarter`, `7 waningCrescent` |
| Weather-change fields | `0 steady`, `1 increase`, `2 decrease` |
| Historical `condition` | `0 temperatureMin`, `1 temperatureMax`, `2 precipitation`, `3 snow` |
| Historical `deviation` | `0 muchHigher`, `1 higher`, `2 normal`, `3 lower`, `4 muchLower` |
| Historical `baselineType` | `0 mean` |
| Metadata `sourceType` | `0 appleInternal`, `1 modeled`, `2 station` |
| Pollutant `unit` | `0 partsPerBillion`, `1 microgramsPerCubicMeter` |
| Air-quality `previousDayComparison` | `0 unknown`, `1 muchWorse`, `2 worse`, `3 same`, `4 better`, `5 muchBetter` |

### Alert codes

| Field | Code → name |
|---|---|
| `severity` | `0 unknown`, `1 extreme`, `2 severe`, `3 moderate`, `4 minor` |
| `significance` | `0 unknown`, `1 watch`, `2 bulletin`, `3 emergency`, `4 extreme`, `5 forecast`, `6 localAlerts`, `7 message`, `8 outlook`, `9 report`, `10 statement`, `11 warning`, `12 advisory` |
| `urgency` | `0 unknown`, `1 immediate`, `2 expected`, `3 future`, `4 past` |
| `certainty` | `0 unknown`, `1 observed`, `2 likely`, `3 possible`, `4 unlikely` |
| `importance` | `0 normal`, `1 low`, `2 high` |
| `responses[]` | `0 none`, `1 shelter`, `2 evacuate`, `3 prepare`, `4 execute`, `5 avoid`, `6 monitor`, `7 assess`, `8 allClear` |

### Next-hour and content-placement codes

| Field | Code → name |
|---|---|
| `forecastToken` | `0 clear`, `1 start`, `2 stop`, `3 startStop`, `4 stopStart`, `5 constant` |
| Condition parameter `type` | `0 firstAt`, `1 secondAt` |
| `beginCondition` / `endCondition` | `0 clear`, `1 hail`, `2 possibleHail`, `3 sleet`, `4 possibleSleet`, `5 heavyRain`, `6 rain`, `7 drizzle`, `8 possibleDrizzle`, `9 heavySnow`, `10 snow`, `11 flurries`, `12 possibleFlurries` |
| News `placement` | `0 airPressureDetails`, `1 airQualityDetails`, `2 humidityDetails`, `3 moonDetails`, `4 precipitationDetails`, `5 precipitationTrendDetail`, `6 severeWeather`, `7 sunriseSunsetDetails`, `8 temperatureDetails`, `9 temperatureFeelsLikeDetails`, `10 temperatureTrendDetail`, `11 trends`, `12 uvDetails`, `13 visibilityDetails`, `14 windDetails` |

Treat the string name as authoritative even when a code table is shown here.

## Historical comparisons

`currentValue` and `baselineValue` use Celsius for `temperatureMin`/`temperatureMax` and millimeters for `precipitation`/`snow`. `deviation.name` gives the qualitative comparison.

Apple defines high/low temperature comparisons against long-term averages dating to approximately 1970. Precipitation and snowfall comparisons use averages over the preceding 30 days. `baselineStartsAt` identifies the baseline period when supplied. The array is ordered by significance of deviation.

## Refresh and availability values

| Value | Meaning |
|---|---|
| `updated` | A live request completed and returned normalized data. |
| `cacheAlreadyFresh` | Existing data was still fresh, so no update was required. |
| `timedOut` | The bounded refresh did not complete in time; inspect returned timestamps before using the data as current. |
| `skipped` | No refresh was attempted, normally because `--cached` was requested. |
| `temporarilyUnavailable` | The provider marked that specific dataset temporarily unavailable. |
| `expiresAt` | Provider/cache validity boundary, not a promise that conditions cannot change earlier. |

Live `location.availability` reports three independently varying products: `airQuality`, `alerts`, and `nextHour`.

| Dataset status | Meaning |
|---|---|
| `available` | WeatherKit supports and returned the product for this coordinate. An alerts array can still be empty because there are no active alerts. |
| `temporarilyUnavailable` | The product is normally supported but was not available for this request; retry later. |
| `unsupported` | WeatherKit does not offer that product for the coordinate. |
| `unknown` | The CLI received a future/unrecognized WeatherKit status and preserved it safely. |

## Primary references

- [Apple WeatherKit](https://developer.apple.com/documentation/weatherkit/)
- [Apple Weather attribution](https://developer.apple.com/documentation/weatherkit/weatherattribution)
- [Apple WeatherKit alert severity](https://developer.apple.com/documentation/weatherkitrestapi/severity)
- [Apple WeatherKit alert urgency](https://developer.apple.com/documentation/weatherkitrestapi/urgency)
- [Apple WeatherKit alert certainty](https://developer.apple.com/documentation/weatherkitrestapi/certainty)
- [Apple WeatherKit pressure trend](https://developer.apple.com/documentation/weatherkitrestapi/pressuretrend)
- [Apple WeatherKit historical comparisons](https://developer.apple.com/documentation/weatherkit/historicalcomparison)
- [Government of Canada AQHI scale](https://www.canada.ca/en/environment-climate-change/services/air-quality-health-index/about.html)
- [U.S. EPA/AirNow AQI scale](https://www.airnow.gov/aqi/aqi-basics/)
- [U.S. EPA UV Index scale](https://www.epa.gov/sunsafety/uv-index-scale-0)
