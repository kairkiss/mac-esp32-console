# Known Limits

Mac-ESP32 Console `v7.0.0` is the first daily stable release. `v7.1.0-rc2` is the Wi-Fi migration/recovery release candidate in the Native Expression Engine line. It intentionally keeps several boundaries.

## Network V2 development build

- `v7.1.0-rc3-dev` is not an accepted release candidate. The full real-device
  A-M migration matrix is still required.
- BLE provisioning requires macOS Bluetooth permission and an OLED-confirmed
  pairing code.
- Wi-Fi profile credentials are stored in ESP32 Preferences; this build does
  not enable encrypted NVS.
- The NimBLE firmware currently uses about 90% of the default 1.31 MB app
  partition, leaving limited room for future firmware features.
- WPA/WPA2 personal and explicit open networks are supported. Enterprise Wi-Fi
  and captive portals are not.
- Setup AP remains a documented fixed-password recovery surface and must not be
  exposed beyond local physical recovery.

## Security

- OTA uses a shared token, but firmware is not cryptographically signed.
- The project is designed for a trusted local network.
- Node-RED, MQTT, Setup AP and OTA endpoints should not be exposed to the public internet.
- There is no formal multi-user permission system.

## Shortcuts

- Basic Shortcuts actions can call the local Node-RED endpoint.
- Complex DisplayKit scenes and Chinese bitmap rendering still require the Mac app.
- Native App Intents / Siri actions are not included in `v7.0.0`.

## Apple Context

- Apple Music, Spotify, Calendar and window-title context depend on macOS permissions and app availability.
- If Spotify is not installed or Music is not running, those providers are skipped.
- Calendar reminders require Calendar permission.

## ESP32 Expression

- `v7.1.0-rc2` keeps first-stage native expression hints, isolated expression face rendering, reconnect cleanup and personality polish for Mac-context expression behavior.
- This is release-candidate work before final v7.1 stable: not every mood has a unique drawing.
- Motion effects are deliberately conservative for the 128x64 monochrome OLED.
- Expression mainly affects the face scene and does not override complex bitmap/text scenes.
- Reconnect cleanup is improved, but real-device observation is still recommended after Wi-Fi/MQTT interruptions.
- Music and Calendar behavior depends on macOS permissions and whether Music/Spotify/Calendar data is actually available.
- The existing FaceEngine remains intentionally conservative and is skipped only while an active native expression owns the face scene.
- Expression Daily Health is runtime state and resets when the App restarts.
- v7.1.0-rc2 is a release candidate; it is not final v7.1 stable.

## Network Onboarding

- The automatic migration flow targets normal personal WPA/WPA2/WPA3 or open Wi-Fi. Enterprise 802.1X and captive-portal networks are not supported.
- Network V2 BLE provisioning keeps the Mac on its current target Wi-Fi. The old rc2 target/AP/target association flow remains only inside the advanced compatibility fallback and is not the recommended path.
- macOS may leave the no-internet Setup AP automatically. This affects only manual browser/legacy recovery; it does not affect the BLE main path.
- Setup AP uses a documented fixed password and is intended only for trusted local recovery.
- Bonjour is the primary broker identity in Network V2. Stable hostname and last-known/manual IP are visible fallbacks; unusual multi-homed networks may still require advanced diagnosis.

## Device Scope

- The current release is primarily for one device: `desk1`.
- Multi-device management is future work.

## Distribution

- The app is packaged as a macOS app bundle zip.
- There is no notarized installer yet.
- Gatekeeper or local security settings may require manual approval on first launch.

## Logs

- Logs are redacted on export, but redaction is best-effort.
- There is no multi-day rolling file log system yet.
- Diagnostic packages should still be treated as local troubleshooting material.
