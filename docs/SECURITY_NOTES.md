# Security Notes

## Secrets

Do not commit Wi-Fi passwords, Telegram tokens, DeepSeek keys or OTA tokens. The macOS app stores runtime secrets in macOS Keychain.

## OTA

v7.0.0 supports an `X-OTA-Token` shared secret.

- If no token is configured, `/ota/status` reports `security_level=open_lan_alpha`.
- If a token is configured, `/ota/status` reports `security_level=token_required`.
- The token is not returned by `/ota/status`.
- This is LAN hardening, not signed firmware.

Use OTA only on a trusted local network. If upload fails, the ESP32 should keep the current firmware and report `last_ota_error`.

## Setup AP

The setup hotspot should not stay open during normal Wi-Fi/MQTT operation. It opens when Wi-Fi fails, MQTT repeatedly fails, or the user explicitly opens it from the app. Manual sessions default to 10 minutes. Recovery sessions intentionally remain open until configuration succeeds so a wrong password cannot remove the recovery path.

The current Setup AP password is a fixed, documented local-recovery password. Treat it as convenience protection, not strong device authentication. Use only on a trusted local network and close the portal after successful migration. The portal never returns saved Wi-Fi passwords, OTA tokens or API keys.

AP+STA mode can reduce Wi-Fi stability on some routers. Close the setup portal after configuration and avoid leaving it open as a permanent management surface.

## BLE provisioning

Network V2 uses encrypted BLE writes and a rotating six-digit passkey displayed
on the physical OLED. This prevents an unauthenticated nearby client from
silently replacing Wi-Fi credentials. Status and profile reads never include
passwords. BLE advertising is intended for an App-requested session or network
recovery, and stops after verified completion.

ESP32 Preferences are separate for Wi-Fi profiles but are not encrypted NVS in
the current build. Anyone with physical flash access may still recover local
configuration; treat the device as trusted local hardware.

## Telegram

The Telegram bridge is deny-by-default when no chat allow-list is configured. The bot replies with the sender chat_id so the user can copy it into the app. A separate testing toggle can allow all chats temporarily.

## Shortcuts

`/mac-esp32/shortcut` is a local endpoint intended for trusted local Shortcuts. It can wake/sleep the OLED and send simple text. Rich scenes should be rendered by the Mac app.

## Diagnostics

Diagnostic exports include status snapshots, timeline, permission health and policy summaries. They must not include Wi-Fi passwords, Telegram tokens, DeepSeek API keys or OTA tokens.

v7.0.0 adds structured log export. Exported logs are redacted with best-effort patterns for:

- Wi-Fi passwords
- Telegram bot tokens
- OTA tokens
- DeepSeek/API keys
- Authorization headers

Redaction is a safety layer, not permission to share diagnostics publicly. Treat diagnostic packages as local troubleshooting material.

## Trust Boundary

This project is designed for a trusted local network. Do not expose Node-RED, MQTT, Setup AP or OTA endpoints directly to the public internet.
