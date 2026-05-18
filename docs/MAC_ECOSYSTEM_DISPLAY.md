# Mac Ecosystem Display

v7.0.0-beta3 polishes the OLED from manual-only scene presets toward a stable daily humanized Mac companion.

## Display Model

The macOS app now has a `DisplayKit` layer:

- `DisplaySceneID`
- `DisplayLayer`
- `DisplayScenePreset`
- `ScenePresetLibrary`
- `OLEDWidgetRenderer`

The ESP32 still owns local face animation, screen policy, failsafe behavior, MQTT link handling, and compatibility parsing. The Mac app renders richer widgets as 128x64 1bpp bitmaps and sends them through the existing bitmap/page path.

## Scene Presets

First-stage presets:

- `coding`
- `music`
- `calendar`
- `night`
- `dreamcore`
- `diagnostics`
- `ota`
- `network_error`
- `dashboard`

## Smart Orchestrator

`CompanionOrchestrator` evaluates Mac performance, Mac context, ESP32 state, OTA state, quiet hours and user actions. It produces explainable decisions with reasons and records them in the companion timeline.

## Display Automation

The macOS app now evaluates automation rules every few seconds:

- Coding: Terminal, Xcode, VS Code, Cursor, Arduino, Codex and Claude can trigger coding/dashboard scenes with a 60-second cooldown.
- Music: Apple Music or Spotify track changes can trigger the music scene.
- Calendar: the next event within 15 minutes can trigger a calendar reminder once.
- Night/dreamcore: after 23:30 while active, the app can send a quiet ambient scene every 20 minutes.
- Network error: non-`ok` device network reasons can trigger a network error scene if the ESP32 is reachable.

Priority order is: thermal alert > OTA > network alert > manual > calendar/meeting > coding/music > ambient.

Beta3 also applies anti-spam rules: minimum automatic interval, manual override grace, same-song cooldown and same-window cooldown.

Each preset has an id, title, mood hint, duration, priority, source, render strategy, and preview string.

## Widget Renderers

The app can render:

- Mac metric dashboard: CPU, memory, temperature, fan, foreground app
- Now Playing: title, artist, progress
- Calendar next event placeholder
- Network error page
- OTA progress page
- Dreamcore short text page

## Mac Context

First-stage providers:

- Foreground app and window title via NSWorkspace and best-effort AppleScript, with permission warning when blocked.
- Apple Music / Spotify now-playing via best-effort AppleScript, including title, artist, album and progress when available.
- Calendar provider uses EventKit read-only access for the next 24-hour event.
- Reminders provider is currently a placeholder.

Failures return nil or short diagnostics. They should not block the control console. Music and Spotify are checked by bundle id before AppleScript so a missing Spotify install does not trigger the macOS “Where is Spotify?” locator dialog.

## Design Boundary

The Mac app may render high-level scenes and bitmap widgets. It should not go back to the old model of remote-controlling every face frame. ESP32 remains the pet runtime.
