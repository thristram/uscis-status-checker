#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
BUILD_DIR="${TMPDIR:-/tmp}/uscis-performance-check"
mkdir -p "$BUILD_DIR"
xcrun swiftc -Onone -swift-version 6 -module-cache-path "$BUILD_DIR/modules" apps/ios/USCISTracker/Domain/*.swift apps/ios/Tests/Performance/main.swift -o "$BUILD_DIR/performance"
"$BUILD_DIR/performance" design/mock/data/bulletins.json
