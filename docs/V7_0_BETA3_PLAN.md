# v7.0.0-beta3 Plan

Theme: Daily Companion Stabilization.

Beta3 focuses on daily always-on behavior, not new feature surface:

- prevent Spotify/Music AppleScript location prompts
- add Mac ecosystem permission health
- reduce OLED spam with minimum intervals and cooldowns
- protect manual App, Telegram and Shortcuts actions from immediate automation overwrite
- record permission and suppression events in Timeline
- polish Telegram, Shortcuts, OTA and Setup AP daily behavior
- export permission health, policy and suppression summaries in diagnostics
- keep `/bkb/...` and `/mac-esp32/...` compatibility paths

Known limits:

- ESP32 expression hints remain lightweight; full native expression rendering is future work.
- Complex Shortcuts scenes still need Mac App DisplayKit rendering.
- Calendar and window title health depend on macOS permissions.
- OTA token is a LAN shared secret, not signed firmware.
