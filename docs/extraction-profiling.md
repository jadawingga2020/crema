# Extraction Profiling (v9)

Crema 1.8.0 (v9) adds an Extraction Lab built on measured weight data. Every
number shown comes from real scale samples or from a clearly labelled demo
source; phases are never inferred from the shot timer alone.

## Charts

- **Weight vs Time** (amber), **Flow Rate vs Time** (blue) and
  **Pressure vs Time** (green) share one time axis per shot. **Compare**
  stacks all three panels in the same viewport.
- Pinch to zoom (2 s minimum window), drag to pan, double-tap to reset and
  clear the selection, tap to inspect the nearest sample. The live graph
  follows new samples until the user zooms or pans.
- Target bands are gray; critical (off-target) phase markers are red.
- Pressure stays an explicit **Not Connected** placeholder because Crema ships
  with no pressure sensor integration. No simulated pressure is ever generated.

## Data architecture

- `TimeSeriesSample` (`lib/models/time_series.dart`) stores timestamp, elapsed
  seconds, weight, derived flow rate, optional pressure, extraction state and
  data source (`bleScale` / `demoScale`).
- `Shot.timeSeries` is optional in JSON; legacy curve-only shots keep working
  via `Shot.effectiveSeries`, which anchors curve points to the shot date and
  never fabricates pressure.
- `FlowRateCalculator` derives flow from a least-squares slope of weight over a
  trailing window (0.5–3.0 s, default 1.0 s, clamped 0–12 g/s). Changing the
  window recomputes the entire curve from stored weights.
- `BrewController` is the single source of truth for the live run. It keeps
  samples at ≥ 0.08 s cadence, pairs pressure readings within 0.75 s when a
  `PressureDataSource` is injected, and saves a simplified 240-point series
  with phase labels when the shot finishes.

## Pressure sensor contract

`lib/services/pressure/pressure_data_source.dart` defines `PressureDataSource`
and `PressureReading` (bar + timestamp). There is no implementation in the app;
`BrewController` accepts an optional source for future hardware. When no
connected source exists, pressure samples remain `null` and the UI shows
"Not Connected".

## Phases and profile

The five phases — Pre-infusion, Pressure Build-up, Main Extraction, Declining
Flow and Extraction Complete — are confirmed only when the measured weight and
derived flow support them. Until then a phase is shown as unconfirmed rather
than guessed from elapsed time. When no pressure sensor is present, build-up is
described as inferred from flow.

Users can edit each phase's min/max duration and flow target (or final yield
for Extraction Complete) from Settings, the Extraction Lab or the Profile
sheet. Defaults:

| Phase | Duration window | Flow target | Final yield |
| --- | --- | --- | --- |
| Pre-infusion | 1.0–3.5 s | 1.0 g/s | — |
| Pressure build-up | 0.6–2.5 s | 1.70 g/s | — |
| Main extraction | 10–22 s | 2.00 g/s | — |
| Declining flow | 1.5–7.0 s | 1.65 g/s | — |
| Extraction complete | 18–35 s | — | 36 g |

Profiles and the flow window are persisted under `crema.extractionProfile` and
`crema.flowWindow`.

## Professional metrics

Extraction Time, Dose, Yield, Brew Ratio, Average Flow Rate, Peak Flow Rate,
Pressure, Pre-infusion Duration and Brewing Duration are computed only when
their underlying samples exist; otherwise they render as `—`.

## Entry points

- Live Shot flow card → **Open Extraction Lab** (live shot).
- Shot result → Extraction Lab for the saved shot.
- History → Extraction insights card (averages across saved shots and phases
  on target) plus per-shot results.
- Settings → Extraction profile sheet and `Crema 1.8.0 · v9`.
