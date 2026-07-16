#!/usr/bin/env bash
set -euo pipefail

LABEL="com.biankai.mac-esp32-broker"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
rm -f "$PLIST"
echo "Bonjour MQTT broker service removed: $LABEL"
