#!/usr/bin/env bash
# Fails unless the given app opens, with a window, and its Finder preview loads:
#   scripts/check-launch.sh "path/to/Brud Text.app"
# The unit tests run a Debug build, which is signed differently, so only this
# catches a Release build that macOS refuses to start (decision 0009).
set -euo pipefail

app=$(cd "$1" && pwd)
executable="$app/Contents/MacOS/$(defaults read "$app/Contents/Info" CFBundleExecutable)"
preview="$app/Contents/PlugIns/BrudTextQuickLook.appex/Contents/MacOS/BrudTextQuickLook"
framework=BrudCore.framework
seconds_to_open=20
seconds_to_stay_open=3
work=$(mktemp -d)
pid=
# Waiting for the app keeps the shell from reporting that it was killed.
trap 'if [ -n "$pid" ]; then kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi; rm -rf "$work"' EXIT

fail() {
    echo "FAIL $app: $1" >&2
    head -c 600 "$work/log" >&2
    exit 1
}

cat > "$work/has-window.swift" <<'SWIFT'
import CoreGraphics
import Foundation

let pid = Int(CommandLine.arguments[1])
let windows = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
let hasWindow = windows.contains { window in
    let bounds = window[kCGWindowBounds as String] as? [String: Double] ?? [:]
    return window[kCGWindowOwnerPID as String] as? Int == pid
        && window[kCGWindowLayer as String] as? Int == 0
        && bounds["Width", default: 0] > 300 && bounds["Height", default: 0] > 300
}
exit(hasWindow ? 0 : 1)
SWIFT
swiftc -o "$work/has-window" "$work/has-window.swift"

# As a test host with its own home folder, the app never touches the real
# session or settings, and doesn't hand over to a running copy.
mkdir "$work/home"
CFFIXED_USER_HOME="$work/home" XCTestConfigurationFilePath=/dev/null "$executable" > "$work/log" 2>&1 &
pid=$!

opened=false
for _ in $(seq 1 "$seconds_to_open"); do
    sleep 1
    kill -0 "$pid" 2>/dev/null || fail "it quit while opening"
    if "$work/has-window" "$pid"; then opened=true; break; fi
done
$opened || fail "no window after $seconds_to_open seconds"
sleep "$seconds_to_stay_open"
kill -0 "$pid" 2>/dev/null || fail "it quit after opening"
lsof -p "$pid" 2>/dev/null | grep -q "$app/.*$framework" || fail "$framework isn't loaded from the app"

# Outside Finder the preview stops by itself; what counts is that macOS lets
# it load the framework first.
if [ -x "$preview" ]; then
    "$preview" > "$work/log" 2>&1 & preview_pid=$!
    sleep 2
    kill "$preview_pid" 2>/dev/null || true
    wait "$preview_pid" 2>/dev/null || true
    if grep -q "Library not loaded" "$work/log"; then fail "the Finder preview can't load $framework"; fi
fi
echo "ok   $app opens"
