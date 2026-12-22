#!/usr/bin/env bash
# Installs or updates Brud Text from the latest GitHub release:
#   curl -fsSL https://raw.githubusercontent.com/artembru/brud-text/main/scripts/install.sh | bash
# Quits a running Brud Text first (its open tabs come back at the next launch).
set -euo pipefail

url=https://github.com/artembru/brud-text/releases/latest/download/Brud-Text.zip
target="/Applications/Brud Text.app"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

echo "Downloading Brud Text…"
curl -fsSL "$url" -o "$work/Brud-Text.zip"
ditto -x -k "$work/Brud-Text.zip" "$work"

if pgrep -xq "Brud Text"; then
    echo "Quitting the running Brud Text…"
    osascript -e 'quit app "Brud Text"'
    for _ in $(seq 1 50); do pgrep -xq "Brud Text" || break; sleep 0.2; done
fi

rm -rf "$target"
ditto "$work/Brud Text.app" "$target"
# A copy fetched with curl isn't quarantined; clear it anyway in case it was.
xattr -dr com.apple.quarantine "$target" 2>/dev/null || true

echo "Installed $(defaults read "$target/Contents/Info" CFBundleShortVersionString) in /Applications."
# Tells the app it came from the zip, so it doesn't offer to clean up a disk
# image (InstallerCleanup.installScriptArgument).
open "$target" --args -BrudInstalledByScript YES
