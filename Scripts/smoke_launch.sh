#!/bin/bash
# Launch smoke test: install the built .app on a booted simulator, launch it with NO test scenario
# (so ads / ATT / StoreKit init run like a real launch) and verify it is still alive after N seconds.
# usage: smoke_launch.sh <sim-udid> <path-to.app> [seconds]
set -u
SIM="$1"; APP="$2"; SECS="${3:-12}"
BID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP/Info.plist")
xcrun simctl boot "$SIM" 2>/dev/null || true
xcrun simctl bootstatus "$SIM" -b >/dev/null 2>&1 || true
xcrun simctl uninstall "$SIM" "$BID" 2>/dev/null || true
xcrun simctl install "$SIM" "$APP"
start=$(date +%s)
OUT=$(xcrun simctl launch "$SIM" "$BID" 2>&1); echo "launch: $OUT"
PID=$(echo "$OUT" | sed -n 's/.*: \([0-9][0-9]*\)$/\1/p')
[ -n "$PID" ] || { echo "SMOKE FAILED: launch error"; exit 1; }
for i in $(seq 1 "$SECS"); do
  sleep 1
  if ! xcrun simctl spawn "$SIM" launchctl list 2>/dev/null | grep -q "UIKitApplication:$BID"; then
    echo "SMOKE FAILED: app died after ${i}s"
    mkdir -p smoke-out; ls -t ~/Library/Logs/DiagnosticReports/*.ips 2>/dev/null | head -3 | while read f; do cp "$f" smoke-out/; echo "== $f"; head -c 6000 "$f"; done
    xcrun simctl spawn "$SIM" log show --last 1m --predicate "process == \"$(basename "$APP" .app)\"" --style compact 2>/dev/null | tail -60
    exit 1
  fi
done
mkdir -p smoke-out; xcrun simctl io "$SIM" screenshot smoke-out/smoke.png >/dev/null 2>&1 || true
echo "SMOKE OK: $BID alive after ${SECS}s"
