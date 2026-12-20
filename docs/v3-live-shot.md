# Crema v3 · Live Shot

## Architecture

- `lib/state/brew_controller.dart` remains the only source of truth for shot
  time, weight, yield, flow, target and recorded `Shot` data.
- `lib/widgets/espresso/espresso_extraction_animation.dart` owns the visual
  scene and its tickers. It consumes `progress`, `flow`, `state` and `paused`
  read-only.
- `lib/widgets/espresso/espresso_scene_painter.dart` draws the group head,
  portafilter, spouts, streams, droplets, glass, crema, ripples, particles and
  lighting. It never writes data back.
- `BrewScreen` maps `BrewPhase` to `EspressoAnimationState` and renders the
  live layout. Controls call `start`, `pause`, `resume`, `stop` and `reset` on
  `BrewController`.

## State mapping

| Brew state | Animation state | Visual |
| --- | --- | --- |
| idle | `idle` | Empty glass, no streams, READY TO BREW |
| brewing, no weight yet | `preInfusion` | Timer runs, drops form and fall |
| brewing, real flow present | `extracting` | Continuous streams, fill follows real progress, crema forms |
| paused | current state + paused | Frozen frame, no streams |
| done | `complete` | Flow eases out, final level and crema retained, steam |

## Data separation

- Animation progress is `BrewController.progress`; it is never invented.
- Stream thickness uses `BrewController.currentFlow`; it never feeds back into
  weight or flow measurements.
- The animation module has no access to the repository and cannot create
  `Shot` records.
- Demo-mode shots are explicitly stored with `demo: true`.
- Pausing freezes the shot `Stopwatch`, the demo clock and demo timer together,
  so timer, fill and recorded yield stay aligned.

## Lifecycle and performance

- The ambient ticker repeats only during pre-infusion/extraction. It stops when
  paused, complete, the tab is hidden (`TickerMode`), or the app leaves the
  foreground.
- `BrewScreen` pauses an active shot when the app is backgrounded; resuming is
  an explicit user action.
- Controllers and stream subscriptions are disposed with their owning widgets.

## Verification

- `flutter analyze`
- `flutter test`
- Manual on-device checks still required for BLE scale behavior, 60 FPS and
  real-device lifecycles. An iOS release build requires macOS/Xcode.

## Preview images

- `docs/screenshots/v3-live-idle.png`
- `docs/screenshots/v3-live-extracting.png`
