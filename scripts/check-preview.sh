#!/usr/bin/env bash
# Fails unless the given app's Finder preview turns on when a fresh copy is
# first opened, as after a real install, and then shows files in colour:
#   scripts/check-preview.sh "path/to/Brud Text.app" [picture.png]
# Quick Look picks the installed app for the usual types, so the same binaries
# run here under another identity, with a file type of their own (".pyi").
# YAML has no spare file type: if the installed copy draws it, this says so.
# Needs an unlocked screen and permission to record it.
set -euo pipefail
cd "$(dirname "$0")/.."

app=$1
picture=${2:-}
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
seconds_to_show=15
work=$(mktemp -d)
copy="$work/Preview Check.app"
extension="$copy/Contents/PlugIns/BrudTextQuickLook.appex"
extension_id=com.brudastov.previewcheck.quicklook
panel_pid=
close_panel() {
    if [ -n "$panel_pid" ]; then kill "$panel_pid" 2>/dev/null || true; wait "$panel_pid" 2>/dev/null || true; fi
    panel_pid=
}
clean_up() {
    close_panel
    pkill -f "$copy/Contents/MacOS/" 2>/dev/null || true
    pluginkit -r "$extension" 2>/dev/null || true
    "$lsregister" -u "$copy" 2>/dev/null || true
    rm -rf "$work"
}
trap clean_up EXIT

ditto "$app" "$copy"
cat > "$work/rename.py" <<'PYTHON'
import plistlib, sys

app = sys.argv[1]
code_type = "com.brudastov.previewcheck.code"

def edit(path, change):
    with open(path, "rb") as file:
        info = plistlib.load(file)
    change(info)
    with open(path, "wb") as file:
        plistlib.dump(info, file)

def rename_app(info):
    info["CFBundleIdentifier"] = "com.brudastov.previewcheck"
    info["CFBundleName"] = info["CFBundleDisplayName"] = "Preview Check"
    info["CFBundleDocumentTypes"] = []
    info["UTExportedTypeDeclarations"] = [{
        "UTTypeIdentifier": code_type,
        "UTTypeConformsTo": ["public.plain-text"],
        "UTTypeTagSpecification": {"public.filename-extension": ["pyi"]},
    }]

def rename_extension(info):
    info["CFBundleIdentifier"] = "com.brudastov.previewcheck.quicklook"
    info["NSExtension"]["NSExtensionAttributes"]["QLSupportedContentTypes"] = [code_type, "public.yaml"]

edit(f"{app}/Contents/Info.plist", rename_app)
edit(f"{app}/Contents/PlugIns/BrudTextQuickLook.appex/Contents/Info.plist", rename_extension)
PYTHON
python3 "$work/rename.py" "$copy"
codesign -f -s - -o runtime --entitlements QuickLook/QuickLook.entitlements "$extension" 2>/dev/null
codesign -f -s - -o runtime --entitlements App/BrudText.entitlements "$copy" 2>/dev/null

# Only opening the app may turn the preview on: registering it here would hide
# a preview that never starts for people. Like check-launch.sh, the app runs as
# a test host with its own home folder.
is_registered() { [[ $(pluginkit -m -A -i "$extension_id") == *"$extension_id"* ]]; }
if is_registered; then echo "FAIL a preview from an earlier check is still registered" >&2; exit 1; fi
mkdir "$work/home"
open -n -g --env CFFIXED_USER_HOME="$work/home" --env XCTestConfigurationFilePath=/dev/null "$copy"
for _ in $(seq 1 "$seconds_to_show"); do is_registered && break; sleep 1; done
is_registered || { echo "FAIL $app: opening it doesn't turn on the Finder preview" >&2; exit 1; }
echo "ok   the first open turns on the Finder preview"

cat > "$work/panel.swift" <<'SWIFT'
import AppKit

// "window <pid>" prints the number of the panel's window; "colours <png>"
// fails unless the picture has clearly coloured pixels.
let arguments = CommandLine.arguments
if arguments[1] == "window" {
    let windows = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
    for window in windows where window[kCGWindowOwnerPID as String] as? Int == Int(arguments[2]) {
        let bounds = window[kCGWindowBounds as String] as? [String: Double] ?? [:]
        if bounds["Height", default: 0] > 300 { print(window[kCGWindowNumber as String] ?? ""); exit(0) }
    }
    exit(1)
}
guard let data = FileManager.default.contents(atPath: arguments[2]), let picture = NSBitmapImageRep(data: data)
else { exit(1) }
/// Text without colours is at 0; the theme's soft colours reach only 0.36 on a
/// built-in Retina screen, and more on others.
let leastSaturation = 0.2
var coloured = 0
for row in stride(from: 100, to: picture.pixelsHigh, by: 2) {
    for column in stride(from: 0, to: picture.pixelsWide, by: 2) {
        let color = picture.colorAt(x: column, y: row)?.usingColorSpace(.sRGB)
        if let color, color.alphaComponent > 0.5, color.saturationComponent > leastSaturation { coloured += 1 }
    }
}
exit(coloured > 500 ? 0 : 1)
SWIFT
swiftc -o "$work/panel" "$work/panel.swift"

mkdir "$work/files"
cp Fixtures/code/config.yaml "$work/files/config.yaml"
cp Fixtures/code/analysis.py "$work/files/analysis.pyi"

# Opens the file in Quick Look; fails unless it shows in colour in time. Sets
# drawn_by_this_app, which only holds while the panel is open.
drawn_by_this_app=false
shows_in_colour() {
    local window
    qlmanage -p "$1" > "$work/log" 2>&1 &
    panel_pid=$!
    for _ in $(seq 1 "$seconds_to_show"); do
        sleep 1
        window=$("$work/panel" window "$panel_pid") || continue
        screencapture -x -o -l"$window" "$work/panel.png" 2>/dev/null || continue
        if "$work/panel" colours "$work/panel.png"; then
            if pgrep -f "$extension" > /dev/null; then drawn_by_this_app=true; else drawn_by_this_app=false; fi
            close_panel
            return 0
        fi
    done
    close_panel
    echo "FAIL $app: $(basename "$1") has no coloured preview after $seconds_to_show seconds" >&2
    head -c 600 "$work/log" >&2
    if [ -n "$picture" ] && [ -f "$work/panel.png" ]; then cp "$work/panel.png" "$picture"; fi
    return 1
}

# YAML first: a preview process still open from another file would hide who drew it.
shows_in_colour "$work/files/config.yaml"
if $drawn_by_this_app; then
    echo "ok   the Finder preview shows YAML in colour"
else
    echo "note YAML was drawn by the installed Brud Text, not this app: check it in Finder"
fi
shows_in_colour "$work/files/analysis.pyi"
$drawn_by_this_app || { echo "FAIL $app: another app drew the code preview" >&2; exit 1; }
if [ -n "$picture" ]; then cp "$work/panel.png" "$picture"; fi
echo "ok   the Finder preview shows code in colour"
