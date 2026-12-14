#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
python3 scripts/export-bulletins.py --source design/mock/data/bulletins.json
BUILD_DIR="${TMPDIR:-/tmp}/uscis-bulletin-check"
mkdir -p "$BUILD_DIR"
xcrun swiftc -swift-version 6 -warnings-as-errors -module-cache-path "$BUILD_DIR/modules" \
  apps/ios/USCISTracker/Domain/*.swift \
  apps/ios/USCISTracker/Infrastructure/HTTPClient.swift \
  apps/ios/USCISTracker/Infrastructure/BulletinRepository.swift \
  apps/ios/USCISTracker/Infrastructure/LiveBulletinRepository.swift \
  apps/ios/USCISTracker/Infrastructure/OfficialBulletinRepository.swift \
  apps/ios/Tests/BulletinSync/main.swift -o "$BUILD_DIR/bulletin-tests"
"$BUILD_DIR/bulletin-tests" "$PWD" "$@"
