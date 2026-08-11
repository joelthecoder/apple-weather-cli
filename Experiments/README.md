# Weather experiments

These disposable probes test WeatherKit and `weatherd` behavior without rebuilding or changing the production CLI.

```bash
xcrun swift Experiments/weatherkit-probe.swift current 46.230 -80.670
xcrun swift Experiments/weatherkit-probe.swift compact 46.230 -80.670
xcrun swift Experiments/weatherkit-probe.swift selected 46.230 -80.670
xcrun swift Experiments/weatherkit-probe.swift aggregate 46.230 -80.670
xcrun swift Experiments/weatherkit-probe.swift history 46.230 -80.670
xcrun swift Experiments/weatherd-probe.swift runtime
xcrun swift Experiments/weatherd-probe.swift handshake
xcrun swift Experiments/weatherkit-resident-probe.swift 46.230 -80.670 5
```

The WeatherKit probe reports service-plus-encoding time and payload size. The weatherd probe performs read-only Mach-service handshakes and runtime metadata inspection; it does not send a valid weather request or mutate daemon state.

## Results on macOS 26.3

| Theory | Result | Decision |
|---|---|---|
| Ask WeatherKit only for current conditions | 184–228 ms service time; about 9.7 KB | Best minimal live request |
| Ask for current + one day + alerts | about 183 ms; about 22 KB | Best compact summary request |
| Ask for current + hourly + daily + alerts | 219–231 ms; about 485 KB | Use only when forecast arrays are requested |
| Ask for aggregate Weather plus history | 271–292 ms; about 517 KB before normalization | Keep for `--full`, not compact output |
| Keep one WeatherKit host resident | first request about 183 ms; repeats 0.18–0.44 ms | Extremely fast, but a permanent agent is unjustified for a local CLI |
| Connect to raw `weatherd` Mach services | connections were rejected, interrupted, or timed out without private NSXPC archives | Reject: brittle and no speed advantage over WeatherKit |
| Load `WeatherDaemon.framework` directly | runtime metadata is visible, but Swift symbols are unavailable to normal linking and request values require hidden ABI layouts | Reject for production |
| Trace WeatherKit with unified logging | exposed exact requested products, auth flow, cache misses, and server timings | Keep as the fastest diagnostic method |
| Sign the location helper with Apple Development | stable designated requirement across rebuilds; Launch Services registration succeeds | Use when an identity is available; ad-hoc fallback remains |
| Cache the last Core Location fix and placemark | end-to-end `current` fell from 7.8 seconds for the first permission/geocode path to 0.74–0.80 seconds | Use a mode-`0600`, five-minute TTL with `--fresh-location` override |
| Reuse Core Location's recent system fix | forced-location end-to-end time fell from 6.35 to 1.41 seconds while still reverse-geocoding and refreshing weather | Accept a valid system fix no older than five minutes |

The production path is therefore native public WeatherKit in Apple's signed Swift development host, a short-lived structured location cache, and Weather.app's read-only cache only for saved-place identity and app-only fields. It does not impersonate Weather.app or depend on private `weatherd` request ABIs.
