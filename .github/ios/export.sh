#!/usr/bin/env bash
set -euo pipefail

godot="$1"
output="$2"
mkdir -p "$output"

"$godot" --version
"$godot" --headless --import
"$godot" --headless --export-release iOS "$output/JeepneyJam.ipa"

plist="$output/JeepneyJam/JeepneyJam-Info.plist"
test -d "$output/JeepneyJam.xcodeproj"
test -s "$output/JeepneyJam.pck"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $APP_VERSION" "$plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $APP_BUILD" "$plist"
if /usr/libexec/PlistBuddy -c 'Print :ITSAppUsesNonExemptEncryption' "$plist" >/dev/null 2>&1; then
  /usr/libexec/PlistBuddy -c 'Set :ITSAppUsesNonExemptEncryption false' "$plist"
else
  /usr/libexec/PlistBuddy -c 'Add :ITSAppUsesNonExemptEncryption bool false' "$plist"
fi
