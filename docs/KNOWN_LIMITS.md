# Known Limits

Mac-ESP32 Console `v7.0.0` is the first daily stable release. It is stable enough for local daily use, but it intentionally keeps several boundaries.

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

- Expression support is a lightweight preview overlay.
- It is not a complete native Expression Engine.
- The existing FaceEngine remains intentionally conservative.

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
