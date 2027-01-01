#!/usr/bin/env bash
# Package the built izuru binary into Izuru.app (ad-hoc signed).
#
# Why a bundle: macOS local notifications (UNUserNotificationCenter, used
# for pomodoro-complete) only deliver from an app bundle with a bundle id;
# a bare Mach-O binary's notify calls fail silently (observed 2026-12-31:
# "(notification failed)" in the bar status). The bundle also gives a Dock
# icon and Finder launching. Ad-hoc signed (`codesign -s -`), NOT notarized:
# first launch from a quarantined download still needs the usual
# right-click-open or `xattr -d com.apple.quarantine` treatment; the
# homelab darwin activation strips quarantine for declared casks.
#
# Usage: scripts/make-app.sh <binary> <version> [out-dir]
set -euo pipefail

bin="${1:?path to izuru binary}"
version="${2:?version string, e.g. 0.1.3}"
out="${3:-dist}"

app="$out/Izuru.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$bin" "$app/Contents/MacOS/izuru"
chmod +x "$app/Contents/MacOS/izuru"

mkdir -p "$app/Contents/Resources"
icon_src="$(cd "$(dirname "$0")/.." && pwd)/assets/Izuru.icns"
if [ -f "$icon_src" ]; then
  cp "$icon_src" "$app/Contents/Resources/Izuru.icns"
fi

cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>Izuru</string>
    <key>CFBundleExecutable</key>
    <string>izuru</string>
    <key>CFBundleIconFile</key>
    <string>Izuru</string>
    <key>CFBundleIdentifier</key>
    <string>dev.remusa.izuru</string>
    <key>CFBundleName</key>
    <string>Izuru</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$version</string>
    <key>CFBundleVersion</key>
    <string>$version</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST

codesign --force --deep -s - "$app"
echo "built $app"
codesign -vv "$app" 2>&1 | head -3
