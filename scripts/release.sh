#!/usr/bin/env bash
# Builds a universal Release of Brud Text and packs it for GitHub Releases:
#   build/release/Brud-Text-<version>.dmg   to open and drag to Applications
#   build/release/Brud-Text.zip             what scripts/install.sh downloads
# Ad-hoc signed: without a Developer ID (see .env.example), macOS asks to
# confirm the first open of a downloaded copy; the install script avoids that.
# Nothing is uploaded.
set -euo pipefail
cd "$(dirname "$0")/.."

export BRUD_VERSION BRUD_BUILD_NUMBER
BRUD_VERSION=$(scripts/version.sh)
BRUD_BUILD_NUMBER=$(git rev-list --count HEAD)
out=build/release
# Spotlight skips ".noindex" folders, so it finds only the installed copy.
derived=build/release-derived.noindex
app="$derived/Build/Products/Release/Brud Text.app"

rm -rf "$out" "$derived"
mkdir -p "$out"
xcodegen generate --quiet
xcodebuild -project BrudText.xcodeproj -scheme BrudText -configuration Release \
    -derivedDataPath "$derived" ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build -quiet
codesign --verify --deep --strict "$app"

# The build registers itself with macOS; only the installed copy should be
# offered as the Markdown app and the Finder preview.
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
"$lsregister" -u "$app" || true

ditto -c -k --keepParent "$app" "$out/Brud-Text.zip"
staging=$(mktemp -d)
ditto "$app" "$staging/Brud Text.app"
ln -s /Applications "$staging/Applications"
# LZMA: about a fifth smaller than the default zlib.
hdiutil create -quiet -volname "Brud Text $BRUD_VERSION" -srcfolder "$staging" -format ULMO \
    "$out/Brud-Text-$BRUD_VERSION.dmg"
rm -rf "$staging"

# Open what people will download, as they will get it.
unpacked=$(mktemp -d)
ditto -x -k "$out/Brud-Text.zip" "$unpacked/zip"
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$unpacked/dmg" "$out/Brud-Text-$BRUD_VERSION.dmg"
# Opening a copy registers it with macOS, which would then offer it for files.
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
close_copies() {
    "$lsregister" -u "$unpacked/zip/Brud Text.app" || true
    "$lsregister" -u "$unpacked/dmg/Brud Text.app" || true
    hdiutil detach -quiet "$unpacked/dmg" || true
    rm -rf "$unpacked/zip"
}
trap close_copies EXIT
scripts/check-launch.sh "$unpacked/zip/Brud Text.app"
scripts/check-launch.sh "$unpacked/dmg/Brud Text.app"

# A loose app here would show up in Finder as a second Brud Text. Its symbols
# (dSYM) stay, for reading crash reports.
rm -rf "$app"

echo "Brud Text $BRUD_VERSION (build $BRUD_BUILD_NUMBER):"
ls -lh "$out"
