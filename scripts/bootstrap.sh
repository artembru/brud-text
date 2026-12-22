#!/usr/bin/env bash
# Generates the Xcode project from project.yml and builds the app (Debug).
set -euo pipefail
cd "$(dirname "$0")/.."

for tool in xcodegen swiftlint swiftformat; do
    command -v "$tool" >/dev/null || { echo "Missing $tool. Install with: brew install $tool" >&2; exit 1; }
done

# One source for the version: VERSION holds the marketing version, and the build
# number is the commit count, so every build of a later commit sorts higher.
export BRUD_VERSION BRUD_BUILD_NUMBER
BRUD_VERSION=$(scripts/version.sh)
BRUD_BUILD_NUMBER=$(git rev-list --count HEAD 2>/dev/null || echo 1)

xcodegen generate --quiet
# Spotlight skips ".noindex" folders, so Brud Text Dev never shows up beside
# the installed app.
xcodebuild -project BrudText.xcodeproj -scheme BrudText -configuration Debug \
    -derivedDataPath build/dev.noindex -destination 'platform=macOS' build -quiet
echo "Built: build/dev.noindex/Build/Products/Debug/Brud Text Dev.app (version $BRUD_VERSION, build $BRUD_BUILD_NUMBER)"
