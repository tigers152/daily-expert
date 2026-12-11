#!/bin/sh
# Stops and removes the sync server launch agent. Synced progress and the token in the data folder are kept.
LABEL=local.buck.kia-sync
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/$LABEL.plist"
echo "Removed. Data stays in $HOME/Library/Application Support/KnowItAll-sync"
