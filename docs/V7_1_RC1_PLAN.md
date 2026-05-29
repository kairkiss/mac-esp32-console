# v7.1.0-rc1 Plan

`v7.1.0-rc1` is the release candidate for the Native Expression Engine line. It is built on top of the stable `v7.0.0` product baseline and the `v7.1.0-beta2` daily behavior tuning build.

This is not the final v7.1 stable release. The purpose of rc1 is to validate that native ESP32 expression behavior is stable, quiet and explainable enough for daily use before finalizing v7.1.0.

## Scope

- Align App, ESP32 firmware, packaging and docs to `v7.1.0-rc1`.
- Keep the Native Expression Engine behavior from beta2 intact.
- Preserve expression face-layer isolation, reconnect cleanup and TTL fallback.
- Preserve bitmap/text/manual scenes, Telegram, Shortcuts, OTA, Node-RED and MQTT compatibility.
- Keep Expression Daily Health based on structured expression events.
- Strengthen release checklist, known limits and diagnostic export wording.

## Explicit non-goals

- No Siri or App Intents.
- No multi-device management.
- No Web Dashboard or cloud remote access.
- No full AI Agent.
- No signed OTA firmware.
- No large UI redesign.
- No FaceEngine rewrite.
- No MQTT topic redesign.

## RC validation focus

- Developer apps trigger `coding_focus` without overlap or OLED artifacts.
- Apple Music / Spotify only trigger `music_calm` during real playback.
- Open-only, paused, not-running or not-installed music states are explained, not treated as errors.
- Night / Quiet behavior remains low-distraction.
- Network / OTA / thermal states retain priority over ordinary expression behavior.
- Idle / Calendar expressions remain conservative.
- Expression Daily Health and diagnostic export explain applied, skipped, suppressed and cleared behavior.
- Logs remain redacted and collapsed in the app UI.

## Release candidate limits

- Expression Daily Health is runtime state and resets when the App restarts.
- 128x64 monochrome OLED limits animation detail.
- Music, Calendar and window context depend on macOS permissions and app availability.
- OTA uses a token but not signed firmware.
- The current product targets a single trusted local device, `desk1`.
