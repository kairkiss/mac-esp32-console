# Humanized Companion

## Smart Orchestrator

`CompanionOrchestrator` receives:

- Mac performance: CPU, memory, temperature, idle and foreground app
- Mac context: window title, music, calendar
- ESP32 state: online, screen, scene, mood and network reason
- user/system actions: App, Telegram, Shortcuts, OTA

It outputs `CompanionDecision` values such as:

- show scene
- set mood
- wake screen
- screen off
- notify app
- notify Telegram
- do nothing

Every decision carries a reason. The Home page and diagnostics export use this reason to explain behavior.

## Companion Modes

- normal: default visible companion
- focus: manual focus state
- coding: developer app is active
- music: Apple Music or Spotify is playing
- calendar: next event is close
- meeting: meeting/class title detected
- night: late active use
- sleep: locked or long idle
- diagnostics: device checks
- ota: firmware update
- networkError: Wi-Fi/MQTT/Mac heartbeat problem

## Expression Behavior

In `v7.1.0-beta2`, the app computes and sends expression behavior from Mac context and orchestrator decisions. Beta2 keeps face-layer isolation and reconnect cleanup, then tunes daily behavior and improves structured health visibility for coding, music, night, network, OTA, thermal, calendar and idle-calm expression behavior:

- mood
- energy
- attention
- stress
- social
- accessory
- motion
- reason
- ttl
- source
- priority

Typical mappings:

- developer app -> `focus / code / breathe`
- active Now Playing -> `happy / music / bounce`
- quiet hours -> `sleepy / moon / slow_blink`
- network problem -> `confused / wifi / alert`
- thermal alert -> `hot / heat / alert`
- OTA -> `thinking / ota / progress`

If Music or Spotify is open but no active playback is detected, the app skips the music expression and records a timeline reason instead of pretending music is playing.

ESP32 stores and reports these fields through `pet/state` and `pet/telemetry`, including expression TTL, priority, transition and last clear reason.

## Daily Stabilization

RC1 keeps beta3 stabilization and adds:

- bundle/running checks before Music or Spotify AppleScript queries
- Mac ecosystem health for window title, Music, Spotify and Calendar
- manual override grace after App, Telegram and Shortcuts actions
- same-scene, same-song and same-window cooldowns
- quiet-hours suppression with timeline reasons
- permission and suppression diagnostics export
- Home next-step guidance and one-hour behavior summary
- first-run and troubleshooting docs for non-developer setup

## Timeline

The companion timeline records:

- automation decisions
- manual scene sends
- Telegram commands
- quiet-hour suppression
- cooldown and priority suppression
- network/OTA events
- device actions

This avoids mystery automation: the app can show why the OLED changed.

## Expression Engine Beta

v7.1 keeps the existing FaceEngine intact and adds native expression layers driven by App expression hints:

- `music` shows a small music hint.
- `code` shows a cursor/code hint.
- `wifi` / `network` shows a link warning hint.
- `moon` shows a night hint.
- `heat` shows a heat hint.
- `ota` shows a progress hint.

Motion hints remain conservative:

- `breathe` uses the existing face animation.
- `bounce` adds a small music bounce.
- `slow_blink` remains a face/mood-level hint.
- `alert` draws a light warning frame.
- `progress` draws a small progress line.

This is beta daily-test Expression Engine work. It is designed to stay explainable and stable before becoming the final v7.1 Native Expression Engine stable release.
