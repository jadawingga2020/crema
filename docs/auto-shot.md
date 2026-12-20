# Crema v8 · Armed shot detection

The scale is a normal scale until you tap Start. Tapping Start arms the app;
nothing begins until coffee actually lands on the scale. Weighing beans, cups
or other ingredients never starts a shot on its own.

## Start

- Start arms detection on the Live Shot screen. Nothing is counted on screen
  while the app waits: the timer stays at zero and the extraction scene stays
  idle until the first coffee lands.
- The wait itself is still measured quietly. When the first drops arrive, the
  total time starts automatically with that wait already included, then runs
  until the shot stops (auto-finish or the stop button).
- The scale keeps reading normally while armed, so the cup weight is still
  visible.
- `lib/state/auto_shot_detector.dart` watches for the first real coffee rise:
  0.4 g across two rising readings, or a single 0.8 g packet.
- The shot baseline is the weight just before that rise, so the first drops
  stay in the measured yield. Taring is still recommended for exact numbers.
- Cup placement, cup removal and taring are level changes, not espresso.
  Anything faster than 12 g/s resets the baseline instead of starting a shot.
- Tapping Cancel, leaving the Live Shot tab or sending the app to the
  background disarms detection.
- Demo mode skips detection and simulates a full extraction immediately.

## Stop

- `BrewController` checks the shot every 100 ms.
- Once a first drop has arrived, 3 seconds without a 0.2 g change means the
  flow has ended. The shot is stopped and the result screen opens.
- The recorded duration ends at the last real weight gain, so the three-second
  confirmation window is not counted as extraction time.
- Before the first drop there is a 12 second grace period, so a long
  pre-infusion is not cut off early.
- Shots need at least 1 g and 3 seconds to be saved. Very short bumps or cup
  noise are discarded without creating history.
- The normal target auto-stop still applies when enabled.
- Pausing cancels the stop timer; resuming restarts it from the current weight.
- Auto-finish can be disabled in Settings; the target auto-stop has its own
  switch.

## Lifecycle

- Leaving the foreground pauses a running shot, keeping the shot clock and
  scale in sync. The user chooses when to resume.
- Android reports `inactive` for transient overlays such as the permission
  dialog, the notification shade or the app switcher; a running shot keeps
  going while BLE notifications are still arriving.

## Extraction animation

- The espresso scene is still driven only by `BrewController` values: real
  flow and real weight.
- The first grams leave the spout as separate, slower drops. A continuous
  stream only fades in after roughly 2.5 g and real flow, so the pour starts
  drop by drop instead of switching on a full stream immediately.
- Droplet cadence accelerates with measured flow and with the weight already
  in the cup. The phase is integrated frame by frame, so changing flow never
  makes a falling drop jump.
- The cup fill remains `yield / target`; the weight reading is the single
  source for both the fill and the drip behavior.
- Droplets switch from one per side to two per side once the stream is fully
  established. Splash particles only appear after 1.5 g, at the liquid
  surface.

## Chart and layout

- The Live Shot dashboard uses the same interactive `ExtractionGraph` as the
  Extraction Lab: Weight / Flow / Pressure / Compare tabs, legend, target band,
  critical markers, tap tooltip and pinch/drag zoom.
- The v11 layout is kept: a large animated espresso scene above the timer and
  the full-size graph card. On shorter phones the page scrolls, which is the
  intended v11 behaviour rather than shrinking the graph.
- Flow is clamped to 12 g/s before smoothing, so a bumped scale cannot create
  an absurd measurement spike.
- The control dock sits 10 px above the bottom navigation, which already
  accounts for the Android gesture bar.
