# BLE Provisioning

BLE is the primary Network V2 provisioning transport. It lets the Mac stay on
the target Wi-Fi for the whole operation.

## User flow

1. Open **设备与配网** and choose **查找设备**.
2. Select the nearby `MacESP32-desk1` device.
3. Ask the ESP32 to scan Wi-Fi, then select or type an SSID.
4. Enter the password and choose **安全写入并验证**.
5. macOS requests the six-digit code shown on the OLED.
6. Follow the real Wi-Fi, DHCP, Bonjour, MQTT and MacLink stages.

## Security

- The command characteristic requires an encrypted, authenticated BLE link.
- The ESP32 uses a rotating six-digit OLED passkey with bonding, MITM and secure
  connections enabled by NimBLE.
- Passwords are never readable through BLE, MQTT, state or diagnostics.
- Command JSON is fragmented into bounded packets; the firmware accepts at most
  768 bytes.
- BLE advertising stops shortly after a verified completion. It returns on an
  App command or when network recovery is needed.

## Service

- Service: `3F6A0001-4F31-4D43-4553-503332000001`
- Status: `...0002` read/notify
- Data: `...0003` read
- Command: `...0004` encrypted write

The current implementation uses `NimBLE-Arduino 1.4.3`. Classic Bluedroid did
not fit the current OTA partition; NimBLE does, but flash headroom remains a
release consideration.
