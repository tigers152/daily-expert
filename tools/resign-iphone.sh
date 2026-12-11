#!/bin/sh
# Rebuilds, re-signs and reinstalls Know-It-All on the iPhone. An install signed with a free Apple ID stops
# opening after 7 days, so run this about once a week.
#
# Needs: the iPhone connected by cable (or on the same Wi-Fi with Xcode network debugging on), unlocked and
# trusted, and Xcode signed in to your Apple ID once. The first run needs your Team ID:
#   DEVELOPMENT_TEAM=XXXXXXXXXX sh tools/resign-iphone.sh
# (Xcode > Settings > Accounts > your Apple ID > Personal Team shows it). Later runs reuse what Xcode saved.
# Optional: pass the phone's id as the first argument. Otherwise the first connected iPhone is used.
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=${TMPDIR:-/tmp}/kia-resign
mkdir -p "$OUT"

UDID=$1
if [ -z "$UDID" ]; then
  xcrun devicectl list devices --json-output "$OUT/devices.json" > /dev/null 2>&1 || true
  UDID=$(python3 -I - "$OUT/devices.json" <<'PY'
import json, sys
try:
    d = json.load(open(sys.argv[1]))
except Exception:
    sys.exit(0)
for dev in d.get("result", {}).get("devices", []):
    hw = dev.get("hardwareProperties", {})
    conn = dev.get("connectionProperties", {})
    if (hw.get("deviceType") == "iPhone" and hw.get("platform") == "iOS" and hw.get("reality") == "physical"
            and conn.get("tunnelState") in ("connected", "available")):
        print(hw.get("udid") or dev.get("identifier"))
        break
PY
)
fi
[ -n "$UDID" ] || { echo "No iPhone found. Plug it in, unlock it, tap Trust, then run this again."; exit 1; }
echo "Phone: $UDID"

TEAM_ARG=""
[ -n "$DEVELOPMENT_TEAM" ] && TEAM_ARG="DEVELOPMENT_TEAM=$DEVELOPMENT_TEAM"

echo "Building and signing"
cd "$ROOT/KnowItAll"
xcodebuild -project KnowItAll.xcodeproj -scheme KnowItAll -configuration Release \
  -destination "id=$UDID" -derivedDataPath "$OUT/dd" -allowProvisioningUpdates $TEAM_ARG build > "$OUT/build.log" 2>&1 \
  || { echo "Build failed. Last lines of $OUT/build.log:"; tail -15 "$OUT/build.log"; exit 1; }

APP=$(find "$OUT/dd/Build/Products" -name KnowItAll.app -path "*Release-iphoneos*" | head -1)
echo "Installing"
xcrun devicectl device install app --device "$UDID" "$APP"
echo "Launching"
xcrun devicectl device process launch --device "$UDID" com.buckbaker.knowitall || true
echo "Done. This install is good for 7 days. Run again next week."
