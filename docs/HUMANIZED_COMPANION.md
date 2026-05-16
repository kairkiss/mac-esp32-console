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

## ExpressionState

The app computes:

- mood
- energy
- attention
- stress
- social
- accessory
- motion
- reason

The ESP32 currently receives simpler mode/mood hints and bitmap scenes. Future firmware can render the full expression state locally.

## Timeline

The companion timeline records:

- automation decisions
- manual scene sends
- Telegram commands
- quiet-hour suppression
- network/OTA events

This avoids mystery automation: the app can show why the OLED changed.
