#!/usr/bin/env bash
# Runs the unit tests of every package, then the app's document tests.
set -euo pipefail
cd "$(dirname "$0")/.."
for package in Packages/*/; do
    echo "Testing $package"
    swift test --package-path "$package"
done

echo "Testing the app"
export BRUD_VERSION BRUD_BUILD_NUMBER
BRUD_VERSION=$(scripts/version.sh)
BRUD_BUILD_NUMBER=$(git rev-list --count HEAD 2>/dev/null || echo 1)
xcodegen generate --quiet
xcodebuild -project BrudText.xcodeproj -scheme BrudText -derivedDataPath build/dev.noindex \
    -destination 'platform=macOS' test -quiet
