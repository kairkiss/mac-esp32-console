# Shortcuts Integration

Apple Shortcuts can call the local Node-RED HTTP endpoints to control the OLED.

## Display Text

In Shortcuts, add `Get Contents of URL`:

```text
POST http://127.0.0.1:1880/bkb/console/text
Content-Type: application/json
```

Body:

```json
{
  "v": 1,
  "text": "hello",
  "duration_ms": 6000,
  "style": "bubble",
  "source": "shortcuts"
}
```

Steps:

1. URL: `http://127.0.0.1:1880/bkb/console/text`
2. Method: `POST`
3. Header: `Content-Type = application/json`
4. Request body: JSON above

## Display Bitmap

For Chinese or rich layout, render a 128x64 1bpp base64 bitmap first, then:

```text
POST http://127.0.0.1:1880/bkb/console/bitmap
```

## Wake OLED

```text
POST http://127.0.0.1:1880/bkb/console/device
```

Body:

```json
{ "v": 1, "action": "wake", "command": "wake", "source": "shortcuts" }
```

## Screen Off

```json
{ "v": 1, "action": "screen_off", "command": "screen_off", "source": "shortcuts" }
```

## Display Mac Dashboard

Use the scene endpoint:

```text
POST http://127.0.0.1:1880/mac-esp32/console/preset
```

Body:

```json
{ "preset": "dashboard" }
```

If your Node-RED flow does not yet expose `/preset`, use the App's Mac 状态 Dashboard button.

## Trigger Scene

```text
POST http://127.0.0.1:1880/bkb/console/scene
```

```json
{ "v": 1, "scene": "thinking", "duration_ms": 6000, "source": "shortcuts" }
```

## Siri Phrases

- “开始专注小屏”
- “让小屏幕睡觉”
- “显示电脑状态”
- “打开桌面机器人”

## Repair Connection

Shortcuts can open the Mac app or call existing local endpoints, but full repair is better triggered from the app because it may update ESP32 network config and run diagnostics.

Future versions may add App Intents for native Shortcuts actions.
