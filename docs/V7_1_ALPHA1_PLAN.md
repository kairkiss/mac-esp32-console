# v7.1.0-alpha1 Plan

`v7.1.0-alpha1` is an alpha build on top of `v7.0.0` stable. The goal is the first native ESP32 Expression Engine stage, not a new product architecture.

## Scope

- Keep v7.0.0 Product Home, OTA, Telegram, Shortcuts, diagnostics, quiet logs and bitmap display compatible.
- Add a native ESP32 ExpressionState path with `mood`, `energy`, `attention`, `stress`, `accessory`, `motion`, `reason`, `ttl_ms` and `source`.
- Add componentized face drawing layers for eyes, mouth, accessory and motion.
- Add App-side test controls for the supported expression combinations.
- Report expression age, TTL, remaining TTL, source and expired state through `pet/state` and telemetry.

## Supported Alpha Presets

- Coding: `focus` + `code` + `breathe`
- Music: `happy` + `music` + `bounce`
- Night: `sleepy` + `moon` + `slow_blink`
- Network error: `confused` + `wifi` + `alert`
- Thermal: `hot` + `heat` + `alert`
- OTA: `thinking` + `ota` + `progress`

## Priority

Expression affects the default face scene. It does not forcibly override manual text, Chinese bitmap pages, OTA update screens, thermal alerts or network error scenes.

Priority remains:

1. OTA / thermal / network error
2. Manual scene / text / bitmap
3. Automatic expression
4. Idle face

## Alpha Limits

- This is not the final native FaceEngine rewrite.
- Not every historical mood has a unique native drawing.
- Some motion styles are simplified for 128x64 monochrome OLED.
- Complex Chinese display still uses Mac-rendered 1bpp bitmap pages.
