#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
BUILD_DIR="${TMPDIR:-/tmp}/uscis-domain-check"
mkdir -p "$BUILD_DIR"
xcrun swiftc -module-cache-path "$BUILD_DIR/modules" apps/ios/USCISTracker/Domain/*.swift apps/ios/Shared/*.swift apps/ios/Tests/main.swift -o "$BUILD_DIR/domain-tests"
"$BUILD_DIR/domain-tests" design/mock/data/bulletins.json
