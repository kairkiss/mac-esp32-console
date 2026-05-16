# Product Behavior

Mac-ESP32 Console beta2 behaves as a desktop robot rather than a raw engineering panel.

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

Manual display, Telegram commands and Shortcuts actions should take precedence over ordinary automatic scenes. Automation can be paused for 30 minutes.
