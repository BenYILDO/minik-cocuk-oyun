#!/usr/bin/env bash
# GitHub-hosted macOS runner only. Internal testers, never App Review.
set -euo pipefail
umask 077
tmp=$(mktemp -d "$RUNNER_TEMP/minik-beta.XXXXXXXX")
keychain="$tmp/sign.keychain-db"
installed=""
cleanup() {
  if [[ -n "$installed" ]]; then rm -f "$installed"; fi
  security delete-keychain "$keychain" >/dev/null 2>&1 || true
  rm -rf "$tmp"
}
trap cleanup EXIT
key="$tmp/AuthKey_$ASC_KEY_ID.p8"
printf '%s' "$ASC_PRIVATE_KEY" > "$key"
printf '%s' "$IOS_DIST_P12" | base64 -D > "$tmp/dist.p12"
printf '%s' "$IOS_DIST_PROFILE" | base64 -D > "$tmp/profile.mobileprovision"
unset ASC_PRIVATE_KEY IOS_DIST_P12 IOS_DIST_PROFILE
security cms -D -i "$tmp/profile.mobileprovision" > "$tmp/profile.plist"
bundle=com.benyildo.minikdunya
test "$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:application-identifier' "$tmp/profile.plist")" = "$APPLE_TEAM_ID.$bundle"
uuid=$(plutil -extract UUID raw "$tmp/profile.plist")
[[ "$uuid" =~ ^[A-Fa-f0-9-]{36}$ ]]
profiles="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
mkdir -p "$profiles"
test ! -e "$profiles/$uuid.mobileprovision"
installed="$profiles/$uuid.mobileprovision"
cp "$tmp/profile.mobileprovision" "$installed"
password=$(uuidgen)
security create-keychain -p "$password" "$keychain"
security unlock-keychain -p "$password" "$keychain"
security import "$tmp/dist.p12" -k "$keychain" -P "$IOS_DIST_PASSWORD" -T /usr/bin/codesign
unset IOS_DIST_PASSWORD
security set-key-partition-list -S apple-tool:,apple: -s -k "$password" "$keychain" >/dev/null
security list-keychains -d user -s "$keychain"
archive="$RUNNER_TEMP/MinikDunya.xcarchive"
plist="$archive/Products/Applications/MinikDunya.app/Info.plist"
test "$(plutil -extract CFBundleIdentifier raw "$plist")" = "$bundle"
test "$(plutil -extract GADApplicationIdentifier raw "$plist")" = 'ca-app-pub-3940256099942544~1458002511'
opts="$tmp/ExportOptions.plist"
plutil -create xml1 "$opts"
plutil -insert method -string app-store-connect "$opts"
plutil -insert destination -string upload "$opts"
plutil -insert testFlightInternalTestingOnly -bool YES "$opts"
plutil -insert manageAppVersionAndBuildNumber -bool NO "$opts"
plutil -insert signingStyle -string manual "$opts"
plutil -insert teamID -string "$APPLE_TEAM_ID" "$opts"
plutil -insert signingCertificate -string "Apple Distribution" "$opts"
plutil -insert provisioningProfiles -json '{}' "$opts"
/usr/libexec/PlistBuddy -c "Add :provisioningProfiles:$bundle string $uuid" "$opts"
xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist "$opts" -exportPath "$tmp/export" \
  -authenticationKeyPath "$key" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID"
