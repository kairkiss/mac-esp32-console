# v7.1.0-beta1 Plan

`v7.1.0-beta1` is the daily-test phase for the Native Expression Engine. It is not the final v7.1 stable release; `v7.0.0` remains the stable daily baseline.

## Goals

- Verify that native expressions can stay enabled during daily Mac use without spam, overlap, retained-state artifacts or reconnect residue.
- Keep coding, music, night, network, thermal, OTA, calendar and idle-calm expression behavior conservative and explainable.
- Add Expression Daily Health so the App can summarize applied, skipped, suppressed and cleared expression behavior over the last hour.
- Export expression health data in diagnostics for real-device triage.

## Scope

- Keep existing MQTT topics and `/bkb/...` plus `/mac-esp32/...` compatibility endpoints.
- Preserve reconnect cleanup from alpha2 and face-layer isolation from alpha4.
- Preserve alpha5 personality polish.
- Do not add Siri/App Intents, multi-device, Web Dashboard, cloud remote access, signed OTA or a large UI rewrite.

## Validation

- `swift build`
- `./macos/MacESP32Console/script/build_and_run.sh --verify`
- `python3 nodered/make_flow_v6_lite.py`
- `arduino-cli compile --fqbn esp32:esp32:esp32 esp32/bkb_desk_pet_v6_lite`
- `./tools/package_release.sh 7.1.0-beta1 --dry-run`

## Known Limits

- Apple Music and Spotify behavior depends on macOS AppleScript permissions and real playback state.
- Expression Daily Health is based on App runtime Timeline/Logs and resets when the App restarts.
- Native expression rendering remains first-stage and mostly affects the face scene, not manual bitmap/text scenes.
