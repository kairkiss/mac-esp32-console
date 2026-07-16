#!/usr/bin/env bash
set -euo pipefail

LABEL="com.biankai.mac-esp32-broker"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG_DIR="$HOME/Library/Logs/MacESP32Console"
DNS_SD="/usr/bin/dns-sd"
PORT="${MAC_ESP32_MQTT_PORT:-1883}"

[[ -x "$DNS_SD" ]] || { echo "dns-sd is unavailable" >&2; exit 1; }
[[ "$PORT" =~ ^[0-9]+$ ]] || { echo "Invalid MQTT port: $PORT" >&2; exit 1; }

mkdir -p "$(dirname "$PLIST")" "$LOG_DIR"
cat > "$PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>$DNS_SD</string>
    <string>-R</string>
    <string>MacESP32Console</string>
    <string>_mac-esp32-mqtt._tcp</string>
    <string>local.</string>
    <string>$PORT</string>
    <string>protocol=2</string>
    <string>project=mac-esp32-console</string>
    <string>group=desk1</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>ProcessType</key>
  <string>Background</string>
  <key>StandardOutPath</key>
  <string>$LOG_DIR/bonjour-runtime.log</string>
  <key>StandardErrorPath</key>
  <string>$LOG_DIR/bonjour-runtime-error.log</string>
</dict>
</plist>
PLIST

plutil -lint "$PLIST" >/dev/null
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
launchctl enable "gui/$(id -u)/$LABEL"
launchctl kickstart -k "gui/$(id -u)/$LABEL"

echo "Bonjour MQTT broker service installed: $LABEL"
echo "Service: _mac-esp32-mqtt._tcp local. port $PORT"
