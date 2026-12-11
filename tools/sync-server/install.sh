#!/bin/sh
# Installs the Know-It-All sync server on the Mac mini as a launch agent, so it starts at login and restarts if it stops.
# Run on the mini:  sh tools/sync-server/install.sh      Remove it:  sh tools/sync-server/uninstall.sh
# Steps: build kia-merge, create the shared token if there is none (never printed), write the launch agent, load it,
# check /health. The token stays in the data folder with mode 600. Open the file to copy it into the app.
set -e
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
DATA="$HOME/Library/Application Support/KnowItAll-sync"
LABEL=local.buck.kia-sync
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG="$HOME/Library/Logs/KnowItAll-sync.log"
PORT=${KIA_SYNC_PORT:-8791}

echo "1/4 Building kia-merge (the same merge code the app uses)"
(cd "$ROOT/KnowItAll" && swift build -c release --product kia-merge -Xswiftc -enable-testing 2>&1 | tail -2)
[ -x "$ROOT/KnowItAll/.build/release/kia-merge" ] || { echo "kia-merge did not build"; exit 1; }

echo "2/4 Token"
if [ -f "$DATA/token" ]; then
  echo "    keeping the existing token"
else
  python3 "$ROOT/tools/sync-server/server.py" init-token --data "$DATA" > /dev/null
  echo "    created a new token"
fi

echo "3/4 Launch agent"
mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>$LABEL</string>
<key>ProgramArguments</key><array>
<string>/usr/bin/python3</string>
<string>$ROOT/tools/sync-server/server.py</string>
<string>serve</string>
<string>--data</string><string>$DATA</string>
<string>--merge</string><string>$ROOT/KnowItAll/.build/release/kia-merge</string>
<string>--host</string><string>0.0.0.0</string>
<string>--port</string><string>$PORT</string>
</array>
<key>RunAtLoad</key><true/>
<key>KeepAlive</key><true/>
<key>StandardOutPath</key><string>$LOG</string>
<key>StandardErrorPath</key><string>$LOG</string>
</dict></plist>
PL
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"

echo "4/4 Health check"
for i in 1 2 3 4 5 6 7 8; do
  if curl -fsS "http://127.0.0.1:$PORT/health" > /dev/null 2>&1; then
    echo "    the server answers on port $PORT"
    echo "    address for the app: http://$(scutil --get LocalHostName).local:$PORT"
    echo "    token: open the file  $DATA/token  and copy its contents into the app"
    exit 0
  fi
  sleep 1
done
echo "    no answer yet, see $LOG"
exit 1
