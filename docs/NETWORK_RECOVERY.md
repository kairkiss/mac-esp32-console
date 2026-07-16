# Network Recovery

Setup AP is a fallback, not the normal Network V2 path.

Use it when BLE is unavailable, an older firmware is installed, or all saved
profiles fail. Connect to `MacESP32-Setup` once and open `http://192.168.4.1`.
The portal adds a candidate profile while AP+STA remains active. It does not ask
ordinary users for an MQTT IP; broker discovery happens after Wi-Fi and DHCP.

An invalid password or missing SSID rejects only the candidate. Existing
profiles remain. Recovery sessions do not auto-close during candidate validation.
The page continues serving `/status`, `/scan` and `/config` from the non-blocking
main loop.

Open networks require an explicit open-network choice. Enterprise 802.1X and
captive-portal networks are not supported in the current development build.
