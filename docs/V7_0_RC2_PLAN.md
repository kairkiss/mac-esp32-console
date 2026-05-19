# v7.0.0-rc2 Plan

Theme: Quiet Logs & Companion Stability.

rc2 is a small release-candidate polish pass. It does not rewrite the app, Node-RED, MQTT schema, or ESP32 FaceEngine. The goal is to make Mac-ESP32 Console quieter during daily use and easier to diagnose when left running all day.

## Scope

- Upgrade version markers to `v7.0.0-rc2`.
- Keep page logs collapsed by default.
- Show only recent 10 log entries inside the app.
- Export full logs on demand, with redaction.
- Include structured logs in diagnostic packages.
- Add a one-hour Daily Health Summary on Home.
- Keep Timeline focused on “why the companion acted”.
- Keep Logs focused on “what the app did”.
- Add lightweight ESP32 expression preview overlays for accessory and motion hints.

## Quiet Logs

In-app log panels now show:

- total count
- warning count
- error count
- latest important event
- button to show recent 10 entries
- button to export section logs
- button to export all logs

Full logs are not rendered as an infinite scrolling wall in normal pages.

## Daily Health Summary

Home summarizes the last hour:

- automatic scene decisions
- automatic suppressions
- errors
- OLED display events
- Telegram commands
- Shortcuts actions
- network changes
- permission warnings

The summary is intentionally simple. It should answer: “Is this companion stable, or is it thrashing?”

## ESP32 Expression Preview

The firmware still uses the existing FaceEngine. rc2 adds a lightweight overlay for expression hints:

- `music`: music note hint
- `code`: small cursor/code hint
- `wifi` / `network`: link warning hint
- `moon`: night hint
- `heat`: heat hint
- `ota`: progress hint

This is a preview, not the final native expression engine.

## Security

Diagnostic and log exports redact obvious secrets:

- Wi-Fi passwords
- Telegram bot tokens
- OTA tokens
- DeepSeek/API keys
- Authorization headers

## Known Limits

- Log redaction is best-effort pattern matching, not a formal DLP scanner.
- ESP32 expression overlay is intentionally minimal.
- Shortcuts complex DisplayKit scenes still require the Mac app.
- OTA token remains a trusted-LAN shared secret, not signed firmware.
