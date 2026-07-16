# Troubleshooting

## Network V2 provisioning

- **No BLE device:** ensure the ESP32 runs `v7.1.0-rc3-dev`, Bluetooth is on,
  and macOS has granted Bluetooth permission. If the device is currently online,
  **查找设备** first asks it to advertise.
- **Pairing rejected:** compare the macOS prompt with the six-digit OLED code,
  then reconnect. Password writes require an authenticated encrypted link.
- **Wi-Fi connected, MQTT waiting:** run `./tools/doctor.sh`, confirm Mosquitto,
  and reinstall the Bonjour helper with `./tools/install_bonjour_runtime.sh`.
- **Bonjour failed:** inspect `broker_discovery_method`; the device may use a
  stable hostname or last-known IP fallback. This is not reported as Bonjour
  success.
- **Wrong password:** the candidate fails without deleting existing profiles.
  Reconnect over BLE and update the same SSID.
- **BLE unavailable:** use `MacESP32-Setup` and `http://192.168.4.1` once as the
  recovery path.

Do not switch networks merely to test while an active remote/Codex session
depends on the Mac connection. Complete the real A-M matrix in a controlled
local session.

## ESP32 Offline

Current state: device does not publish `pet/state`.

Possible causes:

- ESP32 has no power
- Wi-Fi changed
- MQTT host points to the wrong Mac IP
- Mosquitto or Node-RED is stopped

Next step: open the App Device page, use **更换 Wi-Fi / 恢复连接**, and follow the displayed state. If the portal is not detected, connect the Mac to `MacESP32-Setup`.

Risk: low for the Mac, but OLED and OTA will not work.

## MQTT Failed

Current state: ESP32 has Wi-Fi but cannot reach MQTT.

Possible causes:

- Mac IP changed
- Mosquitto is stopped
- firewall blocks port 1883

Next step: run **检查连接** in the onboarding panel. The App excludes loopback, Setup AP, VPN and virtual interfaces and proposes the current Mac LAN IP.

## Mac Stale

Current state: ESP32 is online but Mac heartbeat is old.

Possible causes:

- Node-RED flow stopped
- macbrain status script failed
- Hammerspoon event bridge stopped

Next step: run `tools/doctor.sh`.

The runtime tolerates short Mac-side stalls under high CPU load before showing stale/offline. If it still flips offline during load, check whether Node-RED and Mosquitto are still running and whether the ESP32 is connected to the same MQTT host.

## Calendar Denied

Calendar is optional. If denied, calendar scenes are skipped.

Next step: grant Calendar permission in macOS settings or ignore calendar features.

## Spotify Not Installed

This is safe. The app skips Spotify and does not show a system locator prompt.

## Telegram Unauthorized

Unknown chat IDs cannot operate the device.

Next step: send any command, copy the returned chat_id, and paste it into the app Telegram settings.

## OTA Fails

Possible causes:

- token missing or wrong
- firmware too large
- OTA partition unavailable
- device rebooted during upload

Next step: read `docs/OTA_UPDATE.md`. Use USB flashing if uncertain.

## Setup AP Still Open

Normal Setup AP sessions are temporary. Recovery mode intentionally stays open after Wi-Fi or candidate verification failure.

Next step: inspect `onboarding_state` and `fallback_reason`. Close Setup AP after a successful migration; leave recovery mode available until the network is fixed.

## Setup AP Page Freezes

`v7.1.0-rc2` uses non-blocking Wi-Fi attempts so `/status`, `/scan` and `/config` can continue responding. If it still freezes, confirm the Mac remains associated with `MacESP32-Setup`, browse to `http://192.168.4.1/status`, and export diagnostics. Captive portals, enterprise Wi-Fi and OS route changes remain possible external causes.

## Wrong Wi-Fi Password

The App first tries to join the target Wi-Fi before changing the device. If ESP32 verification still fails, the candidate is discarded, known-good settings are restored, and Setup AP stays available. Correct the password and submit again; USB flashing should not be required.

## Logs Look Too Quiet

This is expected in v7.1.0-rc2. Page logs are collapsed by default and show only a summary. Click `显示最近 10 条` for the latest entries, or export full logs from the same panel.

## Log Export Contains Secrets

It should not. v7.1.0-rc2 redacts obvious passwords, tokens, API keys and Authorization headers. If you find a secret in an exported diagnostic package, delete that package and treat it as sensitive.
