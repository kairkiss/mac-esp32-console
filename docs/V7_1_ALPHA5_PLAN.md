# v7.1.0-alpha5 Plan

`v7.1.0-alpha5` is a Native Expression Engine alpha polish build. It is not the stable daily release; `v7.0.0` remains the stable baseline.

## Theme

Expression Personality Polish / Mac Companion Personality Deepening.

## Goals

- Make ESP32 native expressions feel less like static icons and more like calm Mac companion behavior.
- Preserve v7.1.0-alpha4 face-layer isolation.
- Preserve reconnect cleanup, TTL expiry, bitmap/text scenes, OTA, Telegram, Shortcuts, MQTT and Node-RED compatibility.
- Keep animation conservative enough for daily use.

## Personality Changes

- Coding / focus: focused eyes, small gaze drift, cursor-like code accessory and breathing line.
- Music: happier eyes, stable notes and gentle bounce.
- Night: sleepy eyes, moon accessory and slow blink.
- Network: Wi-Fi/MQTT/Mac hint with stable alert corners instead of fast full-frame flashing.
- Thermal: hot face with slower heat cues.
- OTA: thinking face with progress cue.
- Idle calm: subtle blink/breathe/look-around through the manual test path.
- Calendar quiet: simple calendar accessory for quiet reminders.

## App Changes

- Device and Automation pages show expression personality and human-readable expression summary.
- Expression test area keeps existing controls and adds conservative alpha test presets.
- Music behavior explanation remains visible without requiring logs.

## Boundaries

- No Siri / App Intents.
- No multi-device system.
- No Web Dashboard or cloud remote access.
- No FaceEngine rewrite.
- No MQTT topic redesign.
- No signed OTA.

## Validation

Use the standard checks:

```sh
cd macos/MacESP32Console
swift build
cd ../..
./macos/MacESP32Console/script/build_and_run.sh --verify
python3 nodered/make_flow_v6_lite.py
~/bin/arduino-cli compile --fqbn esp32:esp32:esp32 esp32/bkb_desk_pet_v6_lite
./tools/package_release.sh 7.1.0-alpha5 --dry-run
```
