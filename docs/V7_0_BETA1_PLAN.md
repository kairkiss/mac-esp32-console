# v7.0.0-beta1 Plan

Theme: Humanized Mac Companion.

This version connects the alpha OTA, device management, DisplayKit, Mac Context, Telegram and Shortcuts work into a product-facing companion layer.

## Added

- Companion Home page for the main product surface.
- Smart Orchestrator that evaluates Mac performance, Mac context, ESP32 state, OTA state, quiet hours and user actions.
- Companion modes: normal, focus, coding, music, calendar, meeting, night, sleep, diagnostics, ota and networkError.
- ExpressionState with mood, energy, attention, stress, social, accessory, motion and reason.
- Companion timeline for explainable decisions.
- TelegramCommandRouter with `/mode`, `/scene`, `/quiet`, `/auto`, `/music`, `/calendar` and `/ota`.
- Unified Shortcuts endpoint: `POST /mac-esp32/shortcut`.
- Diagnostic export now includes companion state, timeline, display timeline, Mac context, OTA status and automation rules.
- ESP32 `pet/state` exposes companion hints: `companion_mode`, `expression_mood`, `display_source`, `last_command_source`.

## Preserved

- `/bkb/...` compatibility endpoints and MQTT topics.
- Existing OTA status/upload behavior.
- Existing setup AP lifecycle controls.
- Existing bitmap Chinese display and paged display.
- Existing Telegram security default: allow-list required unless testing mode is explicitly enabled.

## Limits

- Complex scene rendering still happens in the Mac app as 128x64 bitmaps.
- ESP32 accepts companion hints but does not yet render the full ExpressionState natively.
- Shortcuts can directly do simple device/text/status actions. Complex bitmap scenes are still rendered by the Mac app.
- OTA token is still shared-secret LAN hardening, not signed firmware.
