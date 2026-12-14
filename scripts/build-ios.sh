#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
python3 scripts/generate-ios-project.py
python3 scripts/check-native-data.py
xcodebuild -project apps/ios/USCISTracker.xcodeproj -scheme USCISTracker -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath "${TMPDIR:-/tmp}/uscis-ios-build" CODE_SIGNING_ALLOWED=NO clean build

python3 scripts/check-native-data.py --app "${TMPDIR:-/tmp}/uscis-ios-build/Build/Products/Debug-iphonesimulator/USCISTracker.app"
