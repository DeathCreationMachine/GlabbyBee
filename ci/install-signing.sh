#!/usr/bin/env bash
# Installs the Apple Distribution certificate and the App Store provisioning profiles
# from repository secrets into a temporary keychain. Never prints secret values.
#   DIST_P12_B64       base64 of the distribution .p12
#   DIST_P12_PASSWORD  its password
#   PROFILES_TGZ_B64   base64 of a .tgz holding *.mobileprovision files
# Runs on GitHub Actions (RUNNER_TEMP, GITHUB_ENV) and on Codemagic (CM_ENV; RUNNER_TEMP defaults to a temp dir).
set -euo pipefail
RUNNER_TEMP="${RUNNER_TEMP:-$(mktemp -d)}"
mkdir -p "$RUNNER_TEMP"
KC="$RUNNER_TEMP/ci-signing.keychain-db"
KP="$(uuidgen)"
security create-keychain -p "$KP" "$KC"
security set-keychain-settings -lut 21600 "$KC"
security unlock-keychain -p "$KP" "$KC"
printf '%s' "$DIST_P12_B64" | base64 --decode > "$RUNNER_TEMP/dist.p12"
security import "$RUNNER_TEMP/dist.p12" -k "$KC" -P "$DIST_P12_PASSWORD" -A -t cert -f pkcs12 >/dev/null
rm -f "$RUNNER_TEMP/dist.p12"
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KP" "$KC" >/dev/null
security list-keychains -d user -s "$KC" $(security list-keychains -d user | tr -d '"')
security find-identity -v -p codesigning "$KC" | sed -E 's/[0-9A-F]{40}/<sha1>/'
mkdir -p "$RUNNER_TEMP/profiles" "$HOME/Library/MobileDevice/Provisioning Profiles" "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
printf '%s' "$PROFILES_TGZ_B64" | base64 --decode | tar -xz -C "$RUNNER_TEMP/profiles"
for p in "$RUNNER_TEMP"/profiles/*.mobileprovision; do
  uuid=$(security cms -D -i "$p" | plutil -extract UUID raw -)
  name=$(security cms -D -i "$p" | plutil -extract Name raw -)
  cp "$p" "$HOME/Library/MobileDevice/Provisioning Profiles/$uuid.mobileprovision"
  cp "$p" "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles/$uuid.mobileprovision"
  echo "Installed profile: $name"
done
ENV_FILE="${GITHUB_ENV:-${CM_ENV:-}}"
if [ -n "$ENV_FILE" ]; then echo "CI_KEYCHAIN=$KC" >> "$ENV_FILE"; fi
