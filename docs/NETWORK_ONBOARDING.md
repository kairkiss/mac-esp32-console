# Network Onboarding

## Normal flow

Open **设备与 OTA** and use **更换 Wi-Fi / 恢复连接**.

1. Click **检查连接**. The App checks the ESP32, Setup AP and usable Mac IPv4 addresses.
2. Choose a nearby Wi-Fi or enter its SSID.
3. Enter the password. For a genuinely open network, select **这是无密码开放网络**.
4. Click **更换 Wi-Fi**.
5. Wait for the App to confirm ESP32 online, MQTT connected and MacLink healthy.

The normal flow does not require entering a Portal URL or understanding MQTT_HOST. Those controls remain under **高级选项** for troubleshooting.

## What the App does

For the same Wi-Fi, an online device can receive the candidate configuration through MQTT. For a different Wi-Fi, the App uses a safer migration sequence:

1. Keep or open `MacESP32-Setup` as a recovery path.
2. Join the target Wi-Fi temporarily and detect the Mac IPv4 assigned by that network.
3. Return to `MacESP32-Setup` and submit the candidate SSID, password and detected Mac address.
4. Rejoin the target Wi-Fi.
5. Wait for `pet/state` and verify Wi-Fi, MQTT and MacLink.

The App excludes loopback, the Setup AP subnet, VPN interfaces and common virtual interfaces from automatic MQTT host selection. If more than one useful address remains, it shows a selector.

Because `MacESP32-Setup` has no internet connection, macOS can automatically return to a preferred internet Wi-Fi after a short time. Before scanning or submitting, the App checks the current association and rejoins the Setup AP when needed. In manual browser mode, reconnect `MacESP32-Setup` if `192.168.4.1` suddenly stops responding.

## ESP32 recovery behavior

- Wi-Fi connection attempts run asynchronously; the Setup Portal keeps servicing HTTP.
- `/status` reports onboarding progress without returning a password.
- `/scan` reports nearby SSIDs, RSSI and whether a network is secured.
- `/config` stages a candidate and returns `202 Accepted` before restart.
- The known-good network remains stored until the candidate connects to both Wi-Fi and MQTT.
- A failed candidate is discarded and the last known-good settings are restored.
- Recovery Setup AP remains available after a failure. Recovery mode has no automatic timeout; a manually opened healthy-network portal still uses the normal ten-minute timeout.
- OTA token and expression settings use separate Preferences namespaces and are not overwritten by network migration.

## Open networks

Open Wi-Fi is supported only when **这是无密码开放网络** is explicitly selected. An empty password without that flag is rejected. This prevents an accidental blank field from silently replacing a secured network password.

## Status meanings

- `waiting_for_config`: Setup AP is ready.
- `config_saved`: candidate saved; restart scheduled.
- `verifying_wifi`: ESP32 is testing the candidate Wi-Fi.
- `verifying_mqtt`: Wi-Fi works; MQTT is being verified.
- `completed`: candidate became the known-good configuration.
- `fallback_active`: candidate failed; known-good settings and recovery AP are active.

Diagnostic exports include `network_onboarding.json` and `network_transition_events.json`. Passwords and tokens are never included.

## Recovery

If the App says the portal is not reachable, choose `MacESP32-Setup` in the macOS Wi-Fi menu and retry **检查连接**. The Setup AP address is `http://192.168.4.1`. A completely offline ESP32 cannot receive an MQTT command to open its AP; it must have entered automatic recovery after Wi-Fi failure, or be restarted so the failure can be detected.

Do not expose Setup AP, MQTT, Node-RED or OTA to the public internet. See [Security Notes](SECURITY_NOTES.md).
