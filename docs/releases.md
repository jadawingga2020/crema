# Crema release log

Builds are versioned and never overwrite earlier APKs.

| Build | App version | Version code | APK file | Notes |
| --- | --- | --- | --- | --- |
| v1 | 1.0.0 | 1 | `G:\cofee\Crema-1.0.0.apk` | First test build. |
| v2 | 1.1.0 | 2 | `G:\cofee\Crema-v2.apk` | Animated basket/cup pour on home, live shot curve with TIME / FLOW / RATIO, responsive narrow-screen fixes. |
| v3 | 1.2.0 | 3 | `G:\cofee\Crema-v3.apk` | State-driven espresso extraction animation (`EspressoExtractionAnimation`), pause/resume synchronized with the shot timer and scale, immersive live shot layout with pinned controls, demo shots flagged in history. |
| v4 | 1.3.0 | 4 | `G:\cofee\Crema-v4.apk` | Auto start on the first coffee drops, auto stop and summary when the flow ends, flow-chart spike clamping, auto-detect setting. |
| v5 | 1.4.0 | 5 | `G:\cofee\Crema-v5.apk` | Slow-scale auto-start without touching the screen, transient `inactive` kept armed, weight-synced drip animation, larger live shot graph, raised bottom navigation. |
| v6 | 1.5.0 | 6 | `G:\cofee\Crema-v6.apk` | Thai / English localization with English as the default and a remembered language choice, bundled Noto Sans Thai fallback, taller live shot curve with clean empty state, control dock aligned just above the bottom navigation. |
| v7 | 1.6.0 | 7 | `G:\cofee\Crema-v7.apk` | The scale stays a normal scale until Start is tapped, so weighing beans or ingredients never begins a shot; flow-end auto stop, large live curve and Thai / English localization remain. |
| v8 | 1.7.0 | 8 | `G:\cofee\Crema-v8.apk` | Start arms the live screen instead of starting the timer immediately; the shot begins automatically with the first coffee drops, still auto-finishes when the flow ends, and normal scale use never triggers a shot. |
| v9 | 1.8.0 | 9 | `G:\cofee\Crema-v9.apk` | Extraction Profiling: Extraction Lab with Weight / Flow / Pressure vs Time charts (shared time axis, compare mode, zoom/pan, tooltip), measured time-series architecture with clearly separated real and demo sources, 5 configurable extraction phases, 9 professional metrics, flow-window smoothing, history insights and profile editor. Pressure shows Not Connected because no pressure sensor is integrated. |
| v10 | 1.9.0 | 10 | `D:\Crema\Crema-v10.apk` | Total time now includes the pre-infusion wait from tapping Start until the first drops, shown live, in the shot result and in history (with a pre-infusion + extraction breakdown). The app pairs with the first ICOMON BLE scale it connects to, remembers it, auto-connects to it and ignores other scales until the user forgets the pair. |
| v11 | 1.10.0 | 11 | `D:\Crema\Crema-v11.apk` | Home screen replaces the simple shot curve with the interactive Extraction Lab graph (Weight / Flow / Pressure / Compare tabs, legend, target band, critical markers, pinch/drag zoom & pan, tap tooltip) driven by the live shot, keeping the live stats row and the Extraction Lab shortcut. |
| v13 | 1.12.0 | 13 | `D:\Crema\Crema-v13.apk` | Restores the v11 Live Shot look (large animated scene, full-size Extraction Lab graph card with Compare and the Lab link in the footer) after v12 was cancelled. Keeps the new Start behaviour: Start only arms the app, the timer stays at 00:00.0 until the first coffee drops, then starts automatically with the pre-infusion wait included and runs until the shot stops. |
| v14 | 1.13.0 | 14 | `D:\Crema\Crema-v14.apk` | Smart Pre-infusion Timer (`IDLE -> ARMED -> COUNTDOWN -> PRE_INFUSION -> EXTRACTION -> COMPLETED`) with configurable 2/3/4 s countdown and first-drip threshold (0.3/0.5/0.8 g), monotonic A/B/C timing + wall-clock timestamps, Full Screen one-screen Live Shot dashboard (portrait & landscape, tiny-screen scroll fallback), plus bug fixes (offline scale displays `—`, first-drip `averageFlow` spike guard, demo flag preservation on disconnect, Thai typo fix, Android 3-button nav bottom inset fix, Compare pressure placeholder overflow fix, and ResultScreen curve duration label). |
| v15 | 1.14.0 | 15 | `D:\Crema\Crema-v15.apk` | Live Shot Coffee Visualization layout refinement: refactored `EspressoScenePainter` to a single uniform virtual coordinate system (`310×184`) with tighter group head, basket, twin spouts and glass spacing; reserved bottom caption band so text never overlaps the glass; reduced `_SceneCard` height by ~15% (`h * 0.145` clamped to `84–114` px, `92` px on tiny viewports); tightened top-left/top-right status badges and centered bottom caption; bumped version to `1.14.0+15`. |
| v16 | 1.15.0 | 16 | `D:\Crema\Crema-v16.apk` | Live Shot Dashboard Layout Balancing v2: promoted `READY TO BREW` (and live phase status) into a prominent full-width Hero Header Bar inside `_SceneCard` with larger typography (`InterDisplay 14.5`, glowing indicator dot) and reserved `topReserve` so it never overlaps the group head; increased `_SceneCard` height (`h * 0.215`, clamped `108–168` px, `112` px on tiny viewports) with banner-only fallback when height `< 86` px (e.g. `800×360` landscape); expanded Extraction Graph plot area by tightening card padding (`6,6,6,5`), single-row compact `ChartLegend`, slimmer mode tabs (`28` px), and tighter panel paddings; rebalanced timer (`36` px) and metrics card spacing; aligned panel title above Y-axis labels so `WEIGHT · g` never crowds `60`; bumped version to `1.15.0+16`. |
| v17 | 1.16.0 | 17 | `D:\Crema\Crema-v17.apk` | Restored exact **v13 UI** across the entire Live Shot screen and visualization (`CremaLogo`, tall `232–280` px espresso scene with `READY TO BREW` corner badge, classic scrollable layout, full-size `ExtractionGraphCard` with `TIME / FLOW / RATIO` & Extraction Lab footer, `58` px Start/Pause/Stop dock) while keeping **all v16 functionality** (Smart Pre-infusion state machine `IDLE -> ARMED -> COUNTDOWN -> PRE_INFUSION -> EXTRACTION -> COMPLETED`, configurable 2/3/4 s countdown & 0.3/0.5/0.8 g first-drip threshold, monotonic A/B/C timing + wall-clock timestamps, `averageFlow` spike guard, demo flag preservation on disconnect, offline `—` scale display, Android 3-button nav bottom inset fix, Compare pressure placeholder overflow fix, and Thai typo fix). |
| v18 | 1.17.0 | 18 | `D:\Crema\Crema-v18.apk` | Unified real-time `MultiSeriesExtractionGraph` replacing Weight / Flow / Pressure / Compare tab switching in both Live Shot (keeping v13 UI) and Extraction Lab: simultaneous Weight (g, amber, left axis), Flow Rate (g/s, blue, right axis), optional real Pressure (bar, green, hidden with explicit `Pressure unavailable` badge when no sensor exists), active recipe Target Range band, First Drip vertical marker, live time cursor, critical markers, pinch/drag zoom, double-tap reset and unified tap tooltip; `BrewController` now records real pre-infusion weight samples on the shared timeline with a `1800`-sample ring cap; updated `codemagic.yaml` & `docs/ios-build.md` for App Store / TestFlight signing and packaged clean `Crema-ios-source-v18.zip`. |
| v19 | 1.18.0 | 19 | `D:\Crema\Crema-v19.apk` | Smart Pre-infusion & Automatic First Drip Detection refinement: updated configurable `Shot Start Countdown` choices to `2 / 3 / 5 s` (default `3 s`, persisted in SharedPreferences); recorded & persisted `firstDripWeight` (grams above baseline at confirmed first drip) on `BrewController` and `Shot`; kept `PRE-INFUSION` / `EXTRACTION` breakdown visible throughout `countdown`, `preInfusion`, `extraction`, and `completed`; updated offline hint to explicitly state automatic first-drip detection is unavailable; refreshed clean `Crema-ios-source-v19.zip`. |
| v20 | 1.19.0 | 20 | `D:\Crema\Crema-v20.apk` | Smart Pre-infusion Timer rule + 5-column Metrics Summary Bar on restored v13 UI: `TOTAL TIME` now strictly equals `T2 - T1` (same as Extraction Time) and stays at `00:00.0` during `ARMED`, `COUNTDOWN` (`2 / 3 / 5 s`), and `PRE_INFUSION` until confirmed First Drip from the Bluetooth Scale; added `PRE-INFUSION` column into the single-row Metrics Summary Bar (`SCALE \| PRE-INFUSION \| YIELD \| AVG FLOW \| TARGET`) with tabular figures, top-aligned labels and fixed `19 px` value box; saved `countdownSeconds`, `scaleName`, and `scaleId` in `Shot` JSON (backward compatible); aligned `ResultScreen` curve X-axis corner label with `preInfusionSeconds + duration` while keeping hero `TOTAL TIME` as `T2 - T1`. |
| v21 | 1.19.1 | 21 | `D:\Crema\Crema-v21.apk` | Fixed the iOS Bluetooth bug where the Connect scale sheet reported `Bluetooth is off` even with Bluetooth enabled. `ScaleController.scan()` now waits for `FlutterBluePlus.adapterState` to report a settled state (up to 6 s) instead of reading `adapterStateNow` immediately while iOS still reports `unknown`; distinguishes starting up, permission required, unavailable and off; added Thai translations and 6 unit tests (`112` tests passing, `flutter analyze` clean). Android APK built; rebuild `ios-unsigned` on Codemagic and install the new IPA with Sideloadly for iOS. |
| v22 | 1.20.0 | 22 | `D:\Crema\Crema-v22.apk` | Changed the app identity: Android `applicationId` / `namespace`, Kotlin package, iOS `PRODUCT_BUNDLE_IDENTIFIER` (Runner + RunnerTests) and Codemagic `bundle_identifier` moved from `com.brewlabs.crema` to `com.thanawutwongkongkeaw.crema`; bumped to `1.20.0+22`, updated settings version label, docs, README and tests. Because the Bundle ID changed, v22 is a separate app from v21 (uninstall v21 first; old in-app history is not transferred). Android APK built; for iOS rebuild `ios-unsigned` on Codemagic and reinstall with Sideloadly. |
| v23 | 1.21.0 | 23 | `D:\Crema\Crema-v23.apk` | Added **Shot Comparison** (accessible from History) built only from real saved shot data: Shot A/B selection with duplicate-shot blocking; seven metrics (Dose, Yield, Brew Ratio, Pre-infusion, Total Time, Extraction Time, Average Flow) with raw `B − A` differences; overlay graph of saved Weight/Flow samples on a shared time axis (Weight/Flow/Both modes, separate g and g/s axes, confirmed first-drip timestamp alignment with documented fallback warnings and no fake first-drip marker or pressure); side-by-side saved tasting notes and tags; persisted per-shot Favorite; plain-text report export via clipboard; legacy shots show `—` / `Not recorded`. Bumped to `1.21.0+23`, updated settings label, docs, README and added 18 tests (130 total). `flutter analyze` clean, `flutter test` 130 passing, Android release APK built. iOS not built locally (Windows); rebuild `ios-unsigned` on Codemagic. |
| v24 | 1.22.0 | 24 | `D:\Crema\Crema-v24.apk` | Added **Voice Assistant** using device TTS (`flutter_tts`, Thai/English, auto-prefers female voice when available, `<queries>` `TTS_SERVICE` in `AndroidManifest.xml`, deduplicated once-per-shot cues for Start / Pre-infusion / First Drip / Stop / Shot Saved, persisted Settings card with language, rate, volume, per-event toggles and Test Voice button); bundled new **CREMA icon** across Android/iOS (`#000000` adaptive background + splash); completed **Shot Comparison** interactions (Swap A/B, legend series toggles, tap/drag real-sample inspection with crosshair, persisted Comparison Note, Key Differences summary included in export report). Bumped to `1.22.0+24`, updated settings label, docs, README and tests (`139` passing, `flutter analyze` clean). Android APK installed on S25 Ultra (`SM_S928B`, `R5CX91VP0JJ`) — `com.google.android.tts` bound and connected cleanly with no crashes. iOS not built locally (Windows); rebuild `ios-unsigned` on Codemagic. |

## SHA-256

- v1 (`Crema-1.0.0.apk`): `6585B53C6A8C4C6F24C9527F7D8E9C128C99A06E90C1236A9EB75AE080452C2C`
- v2 (`Crema-v2.apk`): `8DE20AAFA8E46B505CCF579A64C042681F894B12FEA40C9A92556C399067C533`
- v3 (`Crema-v3.apk`): `A9B9A49311A3EE66B52B5540D6F9285E27572763774A1BB7EBEC8021625B4A3E`
- v4 (`Crema-v4.apk`): `0A737B75976AF8CC8998B32C2C025C09EC142E6175AAC9E530347BA64474B33A`
- v5 (`Crema-v5.apk`): `78A67CE605A693D450EE87E4211628EDB4622403658126694CBCC9B60702FD48`
- v6 (`Crema-v6.apk`): `E2CC7E1A4ADFF8D5948C173C9320BDC6CF9617D18FAAF7580CD154E1A52A980C`
- v7 (`Crema-v7.apk`): `06CC2DB3A015BB4BA614129B5F6577056899DA8ABED506163F701D405B1F254A`
- v8 (`Crema-v8.apk`): `AE5AD7F21541DF1837F11F993BE10B44D073F385CA52C31752C0B49636868319`
- v9 (`Crema-v9.apk`): `84763995D7BED0CDD321823370705B13EE56E18F9B6E622BB2140B2614CF285D`
- v10 (`Crema-v10.apk`): `E75568054B88486A47880B72CF956AB036106ACC5AF837B338A8E217786AE654`
- v11 (`Crema-v11.apk`): `43E03E5D8B264D5B3FF3FDC60C0D2EFE0E77D2B73E3F7BAE222E8A7DF6B5FC80`
- v13 (`Crema-v13.apk`): `A43A66AE383A321A047220555AADDB862810E927EE0DB1F67DDFCD03BCC8E7CF`
- v14 (`Crema-v14.apk`): `6C6C047774E3C2DE808B684FD112F20FFDCE822170E3F243826650185E29553E`
- v15 (`Crema-v15.apk`): `D6458C5961A13012DDF10711D4EE69B68D7071CF76D5A99D692E1F9B686D44FF`
- v16 (`Crema-v16.apk`): `86D84F5ABEA4933DBEE6B01F617A97820E1815AC6F5955E042ADBC081C0D5AF1`
- v17 (`Crema-v17.apk`): `672140956BFFA2026B5553CE7B98A542F0C216681B8A95CA9AA6523D0D3CAD4C`
- v18 (`Crema-v18.apk`): `DCEFCB64612D19A2AFF84DA42D051D081BB20ED044B1A339EC6200D908BFEFF4`
- v19 (`Crema-v19.apk`): `FC9FDBA6492A588B27E432CC500070DE70DE3E52B7CA700D90EA89E3D62B00D5`
- v20 (`Crema-v20.apk`): `18D6EF7D2804BD3E24217BD675BF35E890A77D55E66E3B6F15722B4576C6C9C3`
- v21 (`Crema-v21.apk`): `02BBE19082C629957F5F6956031AA9951AE3C903F053AE0B85287C4CB050676A`
- v22 (`Crema-v22.apk`): `26560C4DF1E4C19FBFBD2EFED956C9D42E938AA2C639AFFED73580E8781383CF`
- v23 (`Crema-v23.apk`): `6DE8B46469D6682FB5BDFBB819C37D777C7E1B2748335698B7CAA077174FC715` (`57,119,633` bytes)
- v24 (`Crema-v24.apk`): `A53AB8EEDBE364CD2D44CA8ED1B7A43534A262F29D752CC2D0390438D27955F2` (`55,633,337` bytes)

## Naming for the next builds

- v21 was the Bluetooth adapter-state hotfix (`1.19.1+21`) under Bundle ID `com.brewlabs.crema`.
- v22 was the Bundle ID change (`1.20.0+22`) to `com.thanawutwongkongkeaw.crema`; APK and iOS source are ready.
- v23 was Shot Comparison (`1.21.0+23`).
- v24 is Voice Assistant + new icon + enhanced Shot Comparison (`1.22.0+24`); APK is built and published on GitHub Releases. For iOS rebuild `ios-unsigned` on Codemagic from this commit.
- v25: bump `version` in `app/pubspec.yaml` to `1.23.0+25`, build, then copy the APK to `D:\Crema\Crema-v25.apk`.
- Keep every previous APK in place. Do not overwrite `Crema-1.0.0.apk`, `Crema-v2.apk` through `Crema-v11.apk`, `Crema-v13.apk` through `Crema-v24.apk`.
- Update the version string in `app/lib/screens/settings_screen.dart` as well.
- v12 was cancelled by the user (the one-screen compact layout was not wanted) and is not kept.

## iOS (IPA)

- iOS builds need macOS + Xcode; see `docs/ios-build.md`. This workstation is Windows, so `flutter build ipa` cannot run here (`flutter build` only offers Android/Windows/web targets on Windows); no IPA was produced locally for v13 or v18–v24.
- v20 unsigned IPA was built by Codemagic `ios-unsigned` (`Crema-unsigned.ipa`, `10,721,337` bytes, SHA-256 `8BEACAB35F050451D58C78B823B36FA73F373626E980E0E9DDED5FA919515FD1`) and installed on the iPhone with Sideloadly.
- v21 (`1.19.1+21`): Bluetooth adapter-state fix verified with `flutter analyze` and `flutter test` (112 tests); Android APK `Crema-v21.apk` built.
- v22 (`1.20.0+22`): Bundle ID `com.thanawutwongkongkeaw.crema`; verified with `flutter analyze` and `flutter test` (112 tests). Android APK `Crema-v22.apk` is built; for iOS rebuild `ios-unsigned` on Codemagic from this commit, download the new `Crema-unsigned.ipa`, then install it with Sideloadly (uninstall v21 first because the Bundle ID changed).
- v23 (`1.21.0+23`): Shot Comparison; verified with `flutter analyze` (clean) and `flutter test` (130 tests). Android APK `Crema-v23.apk` is built.
- v24 (current, `1.22.0+24`): Voice Assistant + new `#000000` app icon + enhanced Shot Comparison; verified with `flutter analyze` (clean) and `flutter test` (139 tests). Android APK `Crema-v24.apk` is built and installed on S25 Ultra (`SM_S928B`); iOS was not built on this Windows machine — rebuild `ios-unsigned` on Codemagic from this commit and install with Sideloadly.
- Clean iOS source archive (`Crema-ios-source-v13.zip`): `E86533F6BDED064C5E35CC2C196E07F8DE24964A1444D2F953BC85B0A2B75E67`
- Clean iOS source archive (`Crema-ios-source-v18.zip`): `533FD4067EF87DA587D2F839FB0FCA3D5B6CDDF51B0BC21A1B3C00ED562A4689` (`7,511,371` bytes)
- Clean iOS source archive (`Crema-ios-source-v19.zip`): `46A0FD3E919D5FC205CF41AFC0A3333F06AD5BD347D60D91296C1ACF7E1F2D23` (`7,606,392` bytes)
- Clean iOS source archive (`Crema-ios-source-v20.zip`): `ACD3120BE6D143D063B3C4145D4465D9FC6A6A8DB6CB1719BDD4A498DAE6D946` (`5,175,549` bytes) — version `1.19.0+20`, ready for Codemagic or a Mac.
- Clean iOS source archive (`Crema-ios-source-v21.zip`): `797F188EDBA23C9BA48B3BB7C3498B2863FFCEFBFFADF7918D8A7F04B48524DB` (`5,177,312` bytes) — version `1.19.1+21`, iOS Bluetooth fix.
- Clean iOS source archive (`Crema-ios-source-v22.zip`): `D626A1E3698740A5A597407116A69179A0B1973CF540C2B2A1D1892325569AF3` (`5,177,269` bytes) — version `1.20.0+22`, Bundle ID `com.thanawutwongkongkeaw.crema`.

## Preview images

- `docs/screenshots/v2-home-idle.png`
- `docs/screenshots/v2-home-brewing.png`
- `docs/screenshots/v3-live-idle.png`
- `docs/screenshots/v3-live-extracting.png`
- `docs/screenshots/v13-home-idle.png`
- `docs/screenshots/v13-home-graph.png`
- `docs/screenshots/v13-home-live.png`
- `docs/screenshots/v23-shot-comparison.png` (rendered widget preview, v23)
- `docs/screenshots/v23-shot-comparison-phone.png` (rendered widget preview, v23)
