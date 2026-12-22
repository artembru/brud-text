#!/usr/bin/env bash
# Fails unless the given app's Finder preview shows a code file in colour:
#   scripts/check-preview.sh "path/to/Brud Text.app" [picture.png]
# Quick Look picks the installed app for the usual types, so the same binaries
# run here under another identity, with a file type of their own (".pyi").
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
panel_pid=
clean_up() {
    if [ -n "$panel_pid" ]; then kill "$panel_pid" 2>/dev/null || true; wait "$panel_pid" 2>/dev/null || true; fi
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
    info["NSExtension"]["NSExtensionAttributes"]["QLSupportedContentTypes"] = [code_type]

edit(f"{app}/Contents/Info.plist", rename_app)
edit(f"{app}/Contents/PlugIns/BrudTextQuickLook.appex/Contents/Info.plist", rename_extension)
PYTHON
python3 "$work/rename.py" "$copy"
codesign -f -s - -o runtime --entitlements QuickLook/QuickLook.entitlements "$extension" 2>/dev/null
codesign -f -s - -o runtime --entitlements App/BrudText.entitlements "$copy" 2>/dev/null
"$lsregister" -f "$copy"
pluginkit -a "$extension"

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
var coloured = 0
for row in stride(from: 100, to: picture.pixelsHigh, by: 2) {
    for column in stride(from: 0, to: picture.pixelsWide, by: 2) {
        let color = picture.colorAt(x: column, y: row)?.usingColorSpace(.sRGB)
        if let color, color.alphaComponent > 0.5, color.saturationComponent > 0.4 { coloured += 1 }
    }
}
exit(coloured > 500 ? 0 : 1)
SWIFT
swiftc -o "$work/panel" "$work/panel.swift"

mkdir "$work/files"
cp Fixtures/code/analysis.py "$work/files/analysis.pyi"
qlmanage -p "$work/files/analysis.pyi" > "$work/log" 2>&1 &
panel_pid=$!
for _ in $(seq 1 "$seconds_to_show"); do
    sleep 1
    window=$("$work/panel" window "$panel_pid") || continue
    pgrep -f "$extension" > /dev/null || continue
    screencapture -x -o -l"$window" "$work/panel.png" 2>/dev/null || continue
    if "$work/panel" colours "$work/panel.png"; then
        if [ -n "$picture" ]; then cp "$work/panel.png" "$picture"; fi
        echo "ok   the Finder preview shows code in colour"
        exit 0
    fi
done
echo "FAIL $app: no coloured preview after $seconds_to_show seconds" >&2
head -c 600 "$work/log" >&2
exit 1
