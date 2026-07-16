# Product Behavior

## Network identity

The companion treats Wi-Fi transport as a recoverable product state. BLE adds
profiles without moving the Mac off its current network; the ESP32 selects saved
profiles locally and discovers the broker through Bonjour. Setup AP is reserved
for recovery. Network onboarding never counts an elapsed timeout as success.

Mac-ESP32 Console behaves as a desktop robot rather than a raw engineering panel. `v7.1.0-rc2` adds product-oriented Wi-Fi migration and recovery to the Native Expression Engine release-candidate line on top of the stable v7.0.0 baseline.

## Priority

1. Thermal alert and critical safety state
2. OTA update state
3. Network errors
4. Manual user actions from App, Telegram or Shortcuts
5. Calendar and meeting reminders
6. Coding and music scenes
7. Night and ambient scenes
8. Normal idle companion behavior

High-priority states must not be hidden by normal automation. OTA and network errors are explainable and visible.

## Quiet Behavior

Night behavior is conservative:

- starts at 23:30 and ends at 08:00
- reduce automatic refresh frequency
- avoid repeated ambient text
- avoid scary or cryptic copy
- keep messages short and calm
- allow thermal, OTA, network and manual actions
- write timeline events when ordinary automation is suppressed

Examples:

- 夜深了
- 屏幕轻一点
- 记得保存

## Human-readable Errors

Raw reasons are translated where possible:

- `wifi_failed`: Wi-Fi 没连上
- `mqtt_failed`: MQTT 连不上 Mac
- `mac_stale`: Mac 暂时没心跳
- `node_red_failed`: Node-RED 暂时没回应

## Manual Override

Manual display, Telegram commands and Shortcuts actions take precedence over ordinary automatic scenes. After a manual action, ordinary coding/music/night automation waits for a 30-second grace window. Automation can also be paused for 30 minutes.

## Anti-spam Policy

- minimum automatic scene interval: 60 seconds
- same scene cooldown: 90 seconds
- same song cooldown: 300 seconds
- same window title cooldown: 180 seconds
- night ambient cooldown: 20 minutes
- network error cooldown: 120 seconds
- thermal alert cooldown: 300 seconds

OTA, thermal alerts and network errors can still interrupt ordinary scenes, but they are also rate-limited to avoid constant flashing.

## Expression Behavior

Expression decisions follow the same product rules:

- coding/focus expression is driven by developer foreground apps such as Codex, Terminal, Xcode, VS Code, Cursor and Arduino
- coding/focus uses focused eyes, cursor-like code hints and low-distraction breathing
- music expression requires real Apple Music or Spotify playback, not only an open app
- music uses gentle notes and a small bounce; it should not feel noisy
- music-open-but-paused is recorded as skipped/suppressed, not an error
- if Music is playing but the expression is not applied, the App records whether it was blocked by cooldown, manual override, quiet hours or a higher-priority state
- night expression is quiet, sleepy and slow-blinking
- idle-calm expression is subtle blink/breathe/look-around and is monitored through structured Expression Daily Health during the release-candidate line.
- network, thermal and OTA expressions beat ordinary coding/music/night expressions
- manual text and bitmap scenes remain in control while visible

## Setup AP

The Setup AP should not stay open during normal online operation. Manual AP sessions are time-limited. Recovery sessions remain open after Wi-Fi/candidate failure so the device cannot lose its recovery entry. Candidate settings replace known-good settings only after Wi-Fi and MQTT verification. AP+STA mode can reduce Wi-Fi stability on some routers; close the setup portal after successful configuration.

## Home Guidance

Home should tell the user:

- whether the robot is healthy
- why the current scene is visible
- what the next recommended action is
- whether permissions, Telegram or OTA need attention

If there is no action required, Home should say `桌面机器人运行正常。`

## Quiet Logs

Timeline and logs have separate jobs:

- Timeline explains why the robot acted.
- Logs record what the app did internally.

Normal pages should not render endless log lists. The app shows a log summary and recent 10 entries only. Full logs are exported on demand.

## Daily Health

The Home page should make long-running behavior visible without becoming noisy:

- `过去 1 小时运行稳定，错误 0 次。` when healthy.
- A network-focused message when network changes repeat.
- Error counts visible without forcing the user into Diagnostics.
