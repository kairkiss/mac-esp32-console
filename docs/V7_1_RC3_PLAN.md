# v7.1.0-rc3 Network Architecture V2 Plan

Status: **development build, not a release candidate yet**.

The current public line remains `v7.1.0-rc2`. The local test build is labelled
`v7.1.0-rc3-dev` / build `9303` until the real network migration matrix is
completed by the user.

## Why rc2 was not accepted

The user confirmed that rc2 still could not migrate Wi-Fi naturally. A source
audit confirms four architectural causes:

1. The primary App flow moved the Mac between the target Wi-Fi and
   `MacESP32-Setup`.
2. Fixed sleeps were used around Wi-Fi association and routing changes.
3. A DHCP-issued Mac IPv4 address was persisted as the primary MQTT identity.
4. The ESP32 retained only a known-good/candidate pair instead of multiple
   reusable profiles.

The exact radio/routing failure was not reproduced in this development pass,
because changing the Mac Wi-Fi would interrupt the active Codex session. This
document does not claim that the real migration matrix has passed.

A USB same-network smoke test did expose a development-only startup assertion:
the recovery WebServer was started before the lwIP mailbox existed. The test
build now initializes `WIFI_STA` before `WebServer.begin()` and remained free of
the previous reboot loop during serial observation.

## Architecture

- **Primary provisioning:** encrypted BLE GATT with an OLED pairing code.
- **Daily connection:** up to five persistent Wi-Fi profiles selected by
  availability, priority, RSSI and recent success.
- **Broker identity:** Bonjour `_mac-esp32-mqtt._tcp`, then a stable `.local`
  hostname, then last-known/manual IP.
- **Recovery:** non-blocking Setup AP and browser portal.
- **Success gate:** expected SSID, valid DHCP address, broker resolved, MQTT
  connected, MacLink `ok`, no candidate pending and phase `completed`.

## Release gate

Do not create tag `v7.1.0-rc3` or a GitHub prerelease until the A-M matrix in
[Release Checklist](RELEASE_CHECKLIST.md) is completed. Compile success and a
same-network boot test are necessary but are not substitutes for migration
tests.
