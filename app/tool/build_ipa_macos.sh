#!/usr/bin/env bash
# Builds a release IPA for Crema. Run this on macOS with Xcode + CocoaPods.
set -euo pipefail
cd "$(dirname "$0")/.."

echo "==> flutter pub get"
flutter pub get

echo "==> pod install"
(cd ios && pod install --repo-update)

echo "==> flutter build ipa"
flutter build ipa --release "$@"

echo
echo "IPA output:"
ls -lh build/ios/ipa/*.ipa
