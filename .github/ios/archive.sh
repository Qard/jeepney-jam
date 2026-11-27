#!/usr/bin/env bash
set -euo pipefail

: "${DISTRIBUTION_CERTIFICATE:?Missing IOS_DISTRIBUTION_P12}"
: "${CERTIFICATE_PASSWORD:?Missing IOS_DISTRIBUTION_P12_PASSWORD}"
: "${PROVISIONING_PROFILE:?Missing IOS_APP_STORE_PROFILE}"
output="$1"
umask 077
signing_dir="$(mktemp -d "$RUNNER_TEMP/ios-signing.XXXXXX")"
keychain="$signing_dir/signing.keychain-db"
profile_destination=
cleanup() {
  security delete-keychain "$keychain" 2>/dev/null || true
  if [[ -n "$profile_destination" ]]; then
    rm -f "$profile_destination"
  fi
  rm -rf "$signing_dir"
}
trap cleanup EXIT

printf '%s' "$DISTRIBUTION_CERTIFICATE" | base64 -D > "$signing_dir/distribution.p12"
printf '%s' "$PROVISIONING_PROFILE" | base64 -D > "$signing_dir/app.mobileprovision"
security cms -D -i "$signing_dir/app.mobileprovision" > "$signing_dir/profile.plist"
profile_uuid="$(/usr/libexec/PlistBuddy -c 'Print :UUID' "$signing_dir/profile.plist")"
profiles="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
mkdir -p "$profiles"
profile_destination="$profiles/$profile_uuid.mobileprovision"
cp "$signing_dir/app.mobileprovision" "$profile_destination"

password="$(openssl rand -hex 32)"
security create-keychain -p "$password" "$keychain"
security set-keychain-settings -lut 3600 "$keychain"
security unlock-keychain -p "$password" "$keychain"
security import "$signing_dir/distribution.p12" -k "$keychain" -f pkcs12 -P "$CERTIFICATE_PASSWORD" -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple: -s -k "$password" "$keychain"
security list-keychains -d user -s "$keychain"

xcodebuild archive -project "$output/JeepneyJam.xcodeproj" -scheme JeepneyJam \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath "$output/JeepneyJam.xcarchive" \
  "DEVELOPMENT_TEAM=$APPLE_TEAM_ID" CODE_SIGN_STYLE=Manual \
  'CODE_SIGN_IDENTITY=Apple Distribution' "PROVISIONING_PROFILE_SPECIFIER=$profile_uuid"

cat > "$signing_dir/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>signingStyle</key><string>manual</string>
  <key>teamID</key><string>$APPLE_TEAM_ID</string>
  <key>provisioningProfiles</key>
  <dict><key>$APP_IDENTIFIER</key><string>$profile_uuid</string></dict>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict>
</plist>
PLIST

xcodebuild -exportArchive -archivePath "$output/JeepneyJam.xcarchive" \
  -exportPath "$output/export" -exportOptionsPlist "$signing_dir/ExportOptions.plist"
test -s "$output/export/JeepneyJam.ipa"
printf 'APP_IPA=%s\n' "$output/export/JeepneyJam.ipa" >> "$GITHUB_ENV"
