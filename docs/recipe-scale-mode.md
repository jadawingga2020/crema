# CREMA V28 — Recipe Scale Mode Report & Test Summary

## Version Alignment Note

The feature specification header referenced **CREMA V28**, while the body text mentioned evolving from V22 to V23 (from an earlier draft before v23–v27 shipped). Because the repository in `D:\Crema` is already at **v27 (`1.25.0+27`)** — containing Shot Comparison (v23), Voice Assistant (v24), In-app Updates (v25), Keep Screen Awake (v26), and Live Shot studio redesign + History search/filter/delete (v27) — Recipe Scale Mode was developed **forward as v28 (`1.26.0+28`)** with zero regressions and zero features removed.

## Implemented Features

1. **User-Defined Recipe Builder** (`app/lib/screens/recipe_builder_screen.dart`)
   - Create, Edit, Delete, and Duplicate recipes
   - Add, Edit, Remove, and Reorder ingredients (drag handles + up/down arrows)
   - Explicit empty start state: **zero preset recipes** and **zero forced default tolerances**
   - Live acceptable range preview (`Min – Max g`) and inline validation errors

2. **Custom Asymmetric Tolerance Engine** (`app/lib/analysis/tolerance_engine.dart`)
   - `Minimum Allowed = Target − Allowed Below`
   - `Maximum Allowed = Target + Allowed Above`
   - Inclusive Min/Max boundaries (`BELOW RANGE`, `WITHIN RANGE`, `EXACT TARGET`, `ABOVE RANGE`)
   - Decimal precision with IEEE-754 floating-point artifact protection (`epsilon = 1e-6`)
   - Strict validation (`name`, `target > 0`, `below >= 0`, `above >= 0`, `minimum >= 0`)

3. **Cumulative Sequential Bluetooth Weighing Engine** (`app/lib/state/recipe_weighing_controller.dart`)
   - Reuses existing `ScaleController` (`app/lib/services/ble/scale_controller.dart`) — no duplicate BLE implementation
   - **No tare between ingredients**: `actualWeight = currentCumulative − previousStepReference`
   - Full workflow: `awaitingTare → weighing ↔ paused → completed`
   - Controls: `TARE & START`, `NEXT` / `FINISH`, `BACK`, `PAUSE` / `RESUME`, `REWEIGH`, `UNDO`, and explicit confirmation for revising a confirmed step (tracks `wasEdited`, `revisionCount`, `originalActualWeight`, `editedAt`)
   - Real-time reliability guardrails: rolling stability window + scale `stable` flag, fluctuation detection, negative weight change, unexpected weight removal (`> 1.5 g` drop), disconnection pause, and stale reading detection (`2.5 s`)
   - Demo Mode simulator controls clearly labeled `DEMO SIM` (never mixed with real BLE readings)

4. **Exclusive Scale Session Ownership** (`app/lib/services/ble/scale_ownership.dart`)
   - Coordinates exclusive scale access between `ScaleOwner.espressoShot` (`BrewController`) and `ScaleOwner.recipeScale` (`RecipeWeighingController`)
   - Blocks starting one mode while the other owns the active session and displays localized Thai/English alerts

5. **Voice Alert Integration** (`app/lib/services/voice_assistant.dart`)
   - Reuses existing `VoiceAssistant` TTS service, language, rate, volume, and female-voice selector
   - Exact required phrases:
     - TH Below: `น้ำหนักต่ำกว่าช่วงที่กำหนดแล้วค่ะ`
     - TH Above: `น้ำหนักเกินช่วงที่กำหนดแล้วค่ะ`
     - EN Below: `Ingredient weight is below the allowed range.`
     - EN Above: `Ingredient weight is above the allowed range.`
   - Fires ONLY when weight is fresh, stable, above `0.2 g` (avoids false alarm on empty vessel before pouring), and strictly out of range (`belowRange` / `aboveRange`)
   - Silent for `withinRange`, `exactTarget`, and Min/Max boundary equality
   - Event deduplication prevents repeated announcements of the same status while announcing transitions between `belowRange` and `aboveRange`
   - Independent persisted toggle in **Settings → Voice Assistant → Recipe Scale range alerts**

6. **Backward-Compatible Persistence & Immutable Snapshots** (`app/lib/services/recipe_repository.dart`, `app/lib/models/recipe_models.dart`)
   - Versioned `SharedPreferences` keys separate from espresso shot history (`crema.shots.v1` is untouched):
     - `crema.recipes.schemaVersion` (`1`)
     - `crema.recipes.v1` (editable Recipe Templates)
     - `crema.recipeSessions.v1` (immutable Recipe Session snapshots)
   - Editing or deleting a Recipe Template never alters historical `RecipeSession` records

7. **Live Weighing, Summary, History & Hub UI**
   - `app/lib/screens/recipe_scale_home_screen.dart` (new 4th bottom nav tab `Scale` / `สูตรชั่ง`)
   - `app/lib/screens/recipe_weighing_screen.dart` (premium dark theme, dominant live weight readout, tolerance range visualizer bar, progress strip, cumulative vs step weight, one-handed control dock)
   - `app/lib/screens/recipe_summary_screen.dart`
   - `app/lib/screens/recipe_history_screen.dart`
   - `app/lib/widgets/recipe/recipe_widgets.dart`
   - Full English + Thai copy in `app/lib/l10n/app_strings.dart`

## Automated Verification Results

- `flutter analyze`: **0 issues found**
- `flutter test`: **167 / 167 passed** (156 existing tests + 11 new tests in `app/test/recipe_scale_test.dart`)
  - Tolerance engine boundary & decimal tests: passed (`146=below`, `147=within`, `150=exact`, `155=within`, `156=above`)
  - Empty-start & validation tests (no implicit default tolerances): passed
  - Repository CRUD, duplicate, reorder, shot-history preservation & immutable session snapshot tests: passed
  - Cumulative weighing without tare (`36 + 150 + 100 = 286 g`): passed
  - `BACK`, revision audit trail, `PAUSE`/`RESUME`, `REWEIGH`, `UNDO`: passed
  - Reliability blocking (unstable, negative, removed, disconnected): passed
  - Scale ownership mutual exclusion (`Espresso` vs `Recipe Scale`): passed
  - Voice alerts (exact TH/EN phrases, stable-only, silent in-range/boundaries, deduplication, transitions, ON/OFF toggle, shot cues preserved): passed
  - Responsive widget layout checks at `320×640` and `412×915` (empty home, builder, weighing, summary, history — zero overflow): passed
- Android Release APK: `D:\Crema\Crema-v28.apk`
  - Size: `58,885,198` bytes (`56.2 MB`)
  - SHA-256: `CEEBFB241E2903EF5B89212CF15ABBCF6F2A2C1845FABBA1A488B755C3DE05CC`

## Honest Limitations & Untested Items

- **Physical Bluetooth Scale:** NOT tested with a real physical Icomon BLE scale in this session. Live BLE notification timing, reconnection behavior, and real-world scale stability flag jitter still require manual testing on a physical scale.
- **Physical Android Device:** APK compiled cleanly, but not installed or runtime-tested on a physical Android phone here (including real `flutter_tts` audio output and app-background Bluetooth behavior).
- **Android AAB:** Not built (only APK requested/needed for sideload & GitHub Releases). Run `flutter build appbundle --release` when Play Store publishing is needed.
- **iOS Build:** Cannot run `flutter build ipa` on Windows. Rebuild workflow `ios-unsigned` on Codemagic from this source and sideload via Sideloadly (or sign via TestFlight/App Store).
- **Database Note:** CREMA uses `SharedPreferences` rather than SQLite, so Recipe Scale Mode uses separate versioned `SharedPreferences` JSON keys (`crema.recipes.v1`, `crema.recipeSessions.v1`) to stay lightweight and 100% backward compatible without introducing native SQLite dependencies.
