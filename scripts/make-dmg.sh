#!/usr/bin/env bash
# Packs a built app into a disk image with a designed installer window:
#   scripts/make-dmg.sh "path/to/Brud Text.app" output.dmg "Volume name"
# The app is copied as it is, so its signature stays the same.
set -euo pipefail
cd "$(dirname "$0")/.."

app=$1
dmg=$2
volume_name=$3
room_for_layout_mb=60
work=$(mktemp -d)
files="${work:?}/files"
volume="$work/volume"
draft="$work/draft.dmg"
background="$work/background"
clean_up() {
    hdiutil detach -quiet "$volume" 2>/dev/null || true
    rm -rf "$files"
    rm -f "$draft" "$background.png" "$background@2x.png"
    rmdir "$volume" "$work" 2>/dev/null || true
}
trap clean_up EXIT

mkdir -p "$files/.background" "$volume"
ditto "$app" "$files/Brud Text.app"
ln -s /Applications "$files/Applications"
cp "$app/Contents/Resources/AppIcon.icns" "$files/.VolumeIcon.icns"
swift scripts/installer/draw-background.swift "$background.png" 1
swift scripts/installer/draw-background.swift "$background@2x.png" 2
tiffutil -cathidpicheck "$background.png" "$background@2x.png" -out "$files/.background/background.tiff"

# The layout refers to the picture on the finished volume, so it is written
# there, on a writable draft that is compressed afterwards.
hdiutil create -quiet -volname "$volume_name" -srcfolder "$files" -fs HFS+ -format UDRW \
    -size "${room_for_layout_mb}m" "$draft"
hdiutil attach -quiet -nobrowse -mountpoint "$volume" "$draft"
swift scripts/installer/write-layout.swift "$volume"
SetFile -a C "$volume" # show .VolumeIcon.icns
hdiutil detach -quiet "$volume"
# LZMA: about a fifth smaller than the default zlib.
hdiutil convert -quiet "$draft" -format ULMO -ov -o "$dmg"
