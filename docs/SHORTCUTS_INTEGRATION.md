# Shortcuts Integration

Apple Shortcuts can call the local Node-RED HTTP endpoints to control the OLED.

## Unified Shortcut Endpoint

Use one local endpoint for Shortcuts:

```text
POST http://127.0.0.1:1880/mac-esp32/shortcut
Content-Type: application/json
```

Supported simple actions:

```json
{ "action": "wake", "source": "shortcuts" }
```

```json
{ "action": "screen_off", "source": "shortcuts" }
```

```json
{ "action": "text", "text": "你好", "source": "shortcuts" }
```

```json
{ "action": "status", "source": "shortcuts" }
```

Complex scene actions can return:

```json
{
  "ok": false,
  "needs_app": true,
  "handled_by": "mac_app_required",
  "message": "This scene requires Mac app DisplayKit rendering"
}
```

This is intentional: Node-RED does not render rich 128x64 bitmap scenes. The Mac app owns DisplayKit rendering.

All responses include:

- `ok`
- `action`
- `needs_app`
- `handled_by`
- `message`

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
{ "v": 1, "action": "wake", "source": "shortcuts" }
```

## Screen Off

```json
{ "v": 1, "action": "screen_off", "source": "shortcuts" }
```

## Display Mac Dashboard

Use the unified endpoint first:

```text
POST http://127.0.0.1:1880/mac-esp32/shortcut
```

Body:

```json
{ "action": "scene", "scene": "dashboard", "source": "shortcuts" }
```

If the response says `needs_app=true`, use the App's Mac 状态 Dashboard button or keep the app running for DisplayKit rendering.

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
- “唤醒桌面机器人”
- “小屏幕显示一句话”

## Common Errors

- `needs_app=true`: this action needs the Mac app because DisplayKit must render a bitmap.
- `missing action`: the JSON body must include an `action` field.
- Node-RED offline: start Node-RED and verify `http://127.0.0.1:1880`.
- Device offline: use `/status` first, then repair from the Mac app.
- Complex Chinese/bitmap scenes are rendered by the Mac app, not Node-RED.

## Open the App

Shortcuts can open the app by using the macOS “Open App” action and selecting `Mac-esp32控制台`.

## Repair Connection

Shortcuts can open the Mac app or call existing local endpoints, but full repair is better triggered from the app because it may update ESP32 network config and run diagnostics.

Future versions may add App Intents for native Shortcuts actions.
