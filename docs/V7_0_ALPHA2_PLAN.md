# v7.0.0-alpha2 Plan

Theme: Display Automation + Apple Context + OTA Security Hardening.

This release builds on v7.0.0-alpha1 without removing `/bkb/...` compatibility endpoints or MQTT topics.

## Added

- Automatic scene scheduler in the macOS app.
- Display Event Timeline for recent manual and automatic scene sends.
- Coding, music, calendar, night/dreamcore and network-error automation rules with cooldowns.
- Apple Context enhancements:
  - foreground app and window title with permission warning,
  - Apple Music / Spotify title, artist, album and progress,
  - EventKit calendar next-event lookup,
  - Reminders placeholder for future work.
- More OLED widgets:
  - app context card,
  - focus timer,
  - reminder card,
  - Telegram toast,
  - build status,
  - system alert.
- OTA hardening:
  - multipart/form-data firmware upload,
  - `X-OTA-Token` support,
  - richer `/ota/status`,
  - OTA result/error reporting.
- Setup AP lifecycle:
  - no unconditional AP during normal boot,
  - 10-minute AP timeout,
  - manual open/close commands,
  - AP reason and age in telemetry.
- Telegram default authorization is safer: empty allow-list no longer executes device commands unless testing mode is enabled.

## Limits

- OTA token is a shared-secret LAN guard, not signed firmware.
- Calendar access depends on macOS user approval.
- Now Playing remains best effort and depends on AppleScript permissions.
- Automatic scenes are app-side; ESP32 local failsafe/face logic remains authoritative.
