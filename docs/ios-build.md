# Building the iOS app (IPA)

Flutter cannot compile an iOS app on Windows: `flutter build ipa` needs macOS,
Xcode and the iOS toolchain. The iOS project in `app/ios` is already set up
for release builds:

- Bundle Identifier: `com.thanawutwongkongkeaw.crema`
- Test Target Bundle ID: `com.thanawutwongkongkeaw.crema.RunnerTests`
- Display Name: `Crema`
- App Version / Build Number: read from `app/pubspec.yaml` (`1.22.0+24` for v24)
- iOS Deployment Target: `15.0`
- Flutter / Dart tested on: Flutter `3.50.3` (stable) / Dart `3.14.3`
- Permissions in `Info.plist`: `NSBluetoothAlwaysUsageDescription`, `NSBluetoothPeripheralUsageDescription`
- Podfile macro: `PERMISSION_BLUETOOTH=1`

## Option A — Mac with Xcode (signed IPA)

1. Install Flutter, Xcode (with an iOS SDK) and CocoaPods.
2. Open `app/ios/Runner.xcworkspace` in Xcode, select the **Runner** target,
   open **Signing & Capabilities** and pick your Apple Developer team.
3. From the `app` folder run:

   ```bash
   flutter pub get
   (cd ios && pod install --repo-update)
   flutter analyze
   flutter test
   bash tool/build_ipa_macos.sh --export-method app-store
   ```

   The signed IPA is written to `app/build/ios/ipa/`. Copy the newest `.ipa`
   to `D:\Crema\Crema-v24.ipa` and record its SHA-256 in `docs/releases.md`.

## Option B — Codemagic Cloud CI/CD (no Mac needed)

1. Push this repository (or upload from `D:\Crema\Crema-ios-source-v24.zip`) to
   GitHub / GitLab / Bitbucket.
2. In Codemagic choose **Add application** and connect the repository.
   Codemagic reads `codemagic.yaml` from the repository root.
3. Workflows configured in `codemagic.yaml`:
   - **`ios-unsigned`** — runs `flutter pub get`, `pod install`, `flutter analyze`,
     `flutter test`, builds `--release --no-codesign`, saves `build-ios-unsigned.log`
     and exports `Crema-unsigned.ipa`. Does not require Apple credentials.
   - **`ios-release`** — runs the same checks, applies code signing via
     `xcode-project use-profiles` (which writes
     `/Users/builder/export_options.plist`), builds
     `flutter build ipa --release --export-options-plist=/Users/builder/export_options.plist`
     (Flutter does not allow `--export-method` together with
     `--export-options-plist`), saves `build-ios-release.log` and exports the
     signed `.ipa` for TestFlight / App Store.

### Credentials required from Project Owner for `ios-release` (TestFlight)

Configure these securely in the **Codemagic UI** (never commit them to Git or
paste them into source code):

1. Active **Apple Developer Program** membership
2. **App Store Connect API Key** (Issuer ID, Key ID, `.p8` file) connected under
   Codemagic *Teams → Integrations*
3. **App Store Connect App record** matching bundle ID `com.thanawutwongkongkeaw.crema`
4. **Apple Distribution Certificate** (`.p12` + password) or Automatic signing
   via App Store Connect API Key
5. **App Store Provisioning Profile** for `com.thanawutwongkongkeaw.crema`
6. Explicit approval from the Project Owner before uncommenting the
   `publishing.app_store_connect.submit_to_testflight: true` block in
   `codemagic.yaml`.

## Important

Both Android and iOS read the version from `app/pubspec.yaml`. Always let
`flutter pub get` regenerate `ios/Flutter/Generated.xcconfig` on the macOS build
machine; do not copy Windows paths to macOS.
