#!/usr/bin/env bash
# Generates the Xcode project from project.yml and builds the app (Debug).
set -euo pipefail
cd "$(dirname "$0")/.."

for tool in xcodegen swiftlint swiftformat; do
    command -v "$tool" >/dev/null || { echo "Missing $tool. Install with: brew install $tool" >&2; exit 1; }
done

xcodegen generate --quiet
xcodebuild -project BrudText.xcodeproj -scheme BrudText -configuration Debug \
    -derivedDataPath build -destination 'platform=macOS' build -quiet
echo "Built: build/Build/Products/Debug/Brud Text.app"
