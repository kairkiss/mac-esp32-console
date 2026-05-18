#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if [[ -x "$ROOT/tools/doctor_v6_5.sh" ]]; then
  exec "$ROOT/tools/doctor_v6_5.sh" "$@"
fi

echo "doctor_v6_5.sh not found; checking minimal runtime..."
curl -fsS http://127.0.0.1:1880 >/dev/null && echo "Node-RED: ok" || echo "Node-RED: unavailable"
pgrep -x mosquitto >/dev/null && echo "Mosquitto: running" || echo "Mosquitto: not running"
pgrep -x Hammerspoon >/dev/null && echo "Hammerspoon: running" || echo "Hammerspoon: not running"
