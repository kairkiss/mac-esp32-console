# v7.1.0-alpha4 Fixes

`v7.1.0-alpha4` is a Native Expression Engine alpha polish build. It is not the stable daily release; `v7.0.0` remains the stable baseline.

## Scope

- Fix native expression face-layer overlap on the ESP32 OLED.
- Improve Apple Music / Spotify / Now Playing behavior explainability.
- Preserve v7.1.0-alpha2 reconnect cleanup.
- Preserve bitmap Chinese display, OTA, Telegram, Shortcuts, MQTT and Node-RED compatibility.

## Expression Rendering Isolation

Before alpha4, the firmware drew the legacy FaceEngine face first and then drew native expression eyes and mouth on top of it. In coding/focus expressions this could make the OLED face look overlapped or corrupted.

Alpha4 changes the face render path:

- When an expression is active and the current scene is `face`, ExpressionEngine owns the face layer.
- The display buffer is cleared before drawing native expression eyes, mouth, accessory and motion.
- The legacy FaceEngine is skipped for that frame.
- Text, bitmap and manual scenes are not affected.
- OTA, thermal and network error priority remains higher than ordinary expressions.

## Music Behavior

Opening Apple Music or Spotify is not enough to trigger Music expression. The App only sends `happy/music/bounce` when Now Playing reports active playback.

If music does not trigger, the App records a readable reason:

- Apple Music is open but no active playback was detected.
- Spotify is open but no active playback was detected.
- Music expression suppressed by same song cooldown.
- Music expression suppressed by manual override grace.
- Music expression suppressed by quiet hours.
- Music expression suppressed by higher priority state such as OTA, thermal or network error.
- Music provider AppleScript permission denied.

These reasons appear in Timeline, logs and the Automation page.

## Reconnect Cleanup Still Applies

Alpha4 keeps the alpha2 reconnect safety behavior:

- MQTT reconnect clears stale expression hints.
- Wi-Fi disconnect clears ordinary expressions.
- Network error suppresses ordinary coding/music/night expressions.
- Critical wifi/heat/ota expressions can still display.
- Duplicate expression hints within two seconds are ignored.
- TTL expiry clears accessory and motion back to `none`.

## Known Limits

- v7.1 remains an alpha line.
- Native expression affects the face scene only.
- Complex bitmap/text scenes remain rendered by the Mac App.
- Music detection depends on macOS Automation permission and provider availability.
