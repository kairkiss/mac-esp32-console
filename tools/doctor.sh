#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

LEGACY_STATUS=0
if [[ -x "$ROOT/tools/doctor_v6_5.sh" ]]; then
  "$ROOT/tools/doctor_v6_5.sh" "$@" || LEGACY_STATUS=$?
else
  echo "Legacy runtime checks are unavailable; checking the minimum runtime..."
  curl -fsS http://127.0.0.1:1880 >/dev/null && echo "Node-RED: ok" || { echo "Node-RED: unavailable"; LEGACY_STATUS=1; }
  pgrep -x mosquitto >/dev/null && echo "Mosquitto: running" || { echo "Mosquitto: not running"; LEGACY_STATUS=1; }
  pgrep -x Hammerspoon >/dev/null && echo "Hammerspoon: running" || { echo "Hammerspoon: not running"; LEGACY_STATUS=1; }
fi

BONJOUR_LABEL="com.biankai.mac-esp32-broker"
if launchctl print "gui/$(id -u)/$BONJOUR_LABEL" >/dev/null 2>&1; then
  echo "Bonjour broker discovery: running (_mac-esp32-mqtt._tcp)"
else
  echo "Bonjour broker discovery: unavailable (run tools/install_bonjour_runtime.sh)"
  LEGACY_STATUS=1
fi

exit "$LEGACY_STATUS"
