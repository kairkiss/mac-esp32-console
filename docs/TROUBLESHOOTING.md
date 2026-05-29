# Troubleshooting

## ESP32 Offline

Current state: device does not publish `pet/state`.

Possible causes:

- ESP32 has no power
- Wi-Fi changed
- MQTT host points to the wrong Mac IP
- Mosquitto or Node-RED is stopped

Next step: open the app Device page and click one-key repair. If needed, use Setup AP.

Risk: low for the Mac, but OLED and OTA will not work.

## MQTT Failed

Current state: ESP32 has Wi-Fi but cannot reach MQTT.

Possible causes:

- Mac IP changed
- Mosquitto is stopped
- firewall blocks port 1883

Next step: set MQTT host to the current Mac LAN IP.

## Mac Stale

Current state: ESP32 is online but Mac heartbeat is old.

Possible causes:

- Node-RED flow stopped
- macbrain status script failed
- Hammerspoon event bridge stopped

Next step: run `tools/doctor.sh`.

RC1 tolerates short Mac-side stalls under high CPU load before showing stale/offline. If it still flips offline during load, check whether Node-RED and Mosquitto are still running and whether the ESP32 is connected to the same MQTT host.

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

Setup AP should be temporary.

Next step: close Setup AP from the Device page after configuration.

## Logs Look Too Quiet

This is expected in v7.1.0-rc1. Page logs are collapsed by default and show only a summary. Click `显示最近 10 条` for the latest entries, or export full logs from the same panel.

## Log Export Contains Secrets

It should not. v7.1.0-rc1 redacts obvious passwords, tokens, API keys and Authorization headers. If you find a secret in an exported diagnostic package, delete that package and treat it as sensitive.
