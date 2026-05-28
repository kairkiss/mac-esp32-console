# v7.1.0-beta2 Plan

`v7.1.0-beta2` is a daily behavior tuning build for the Native Expression Engine. It is not the final v7.1 stable release; `v7.0.0` remains the stable daily baseline.

## Theme

Daily Behavior Tuning / Expression RC Preparation.

## Goals

- Keep the beta1 daily behavior that tested well over two days of real use.
- Improve Expression Daily Health accuracy with structured expression events.
- Keep coding, music, night, idle, calendar, network, thermal and OTA behavior conservative.
- Improve diagnostics so applied, skipped, suppressed and cleared expression decisions are easier to inspect.
- Clean wording so v7.1 is described as beta daily-test work, not alpha or stable.
- Prepare the project for `v7.1.0-rc1`.

## Non-Goals

- No Siri / App Intents.
- No multi-device system.
- No Web Dashboard.
- No cloud remote access.
- No FaceEngine rewrite.
- No MQTT topic restructure.
- No Node-RED architecture rewrite.

## Behavior Notes

- Coding/focus still triggers from developer foreground apps, with cooldown and manual override protection.
- Music only triggers from active Now Playing playback.
- Music apps that are open but paused are recorded as skipped, not errors.
- Night and idle remain low-motion and low-frequency.
- Network, thermal and OTA remain higher priority than ordinary coding/music/night behavior.
- Manual text, bitmap and console scenes remain protected from expression overlay.

## Diagnostics

Diagnostics now include structured `expression_events.json` in addition to `expression_daily_health.json`. The events include event type, mode, mood, accessory, motion, personality, priority, source, reason, TTL and suppression/skip/clear reasons.

## Known Limits

- Expression Daily Health is App runtime state and resets when the App restarts.
- Some expression motion remains intentionally subtle for the 128x64 monochrome OLED.
- v7.1.0-beta2 is RC preparation, not final v7.1 stable.
