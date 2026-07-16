# Network Onboarding

The released rc2 flow is retained for compatibility. Network V2 development
uses BLE as the normal **添加或更换 Wi-Fi** path so the Mac stays on its current
network.

## Normal Network V2 flow

1. Open **设备与配网**.
2. Choose **查找设备** and select `MacESP32-desk1`.
3. Choose **扫描附近 Wi-Fi**, or enter an SSID.
4. Enter the password and choose **安全写入并验证**.
5. Enter the six-digit pairing code shown on the OLED.
6. Wait for the real status chain: Wi-Fi, DHCP, Bonjour, MQTT, MacLink,
   completed.

The App does not switch the Mac to `MacESP32-Setup` in this flow and does not
ask for a Mac MQTT IP.

## Existing networks

The ESP32 can store up to five profiles. It scans and chooses an enabled profile
using configured priority, signal strength and recent success. Returning home
from a hotspot should therefore not require another password entry. This exact
environment-switch behavior remains a required real-device rc3 test.

## Recovery

Use **高级与 Setup AP 恢复** only when BLE is unavailable or the device runs an
older firmware. `MacESP32-Setup` and `http://192.168.4.1` remain available as a
non-blocking recovery portal. MQTT host fields are advanced fallbacks only.

See [BLE Provisioning](BLE_PROVISIONING.md), [Wi-Fi Profiles](WIFI_PROFILES.md),
[Bonjour Discovery](BONJOUR_DISCOVERY.md), and [Network Recovery](NETWORK_RECOVERY.md).
