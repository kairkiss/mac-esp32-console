# First Run

> Network V2 development builds use BLE provisioning as the primary path. The
> Mac remains on its normal Wi-Fi; Setup AP is an advanced recovery option.

For `v7.1.0-rc3-dev`, start in **设备与配网**, choose **查找设备**, select the
ESP32, scan Wi-Fi and enter the OLED pairing code when macOS asks. Do not call
the operation complete until Wi-Fi, DHCP, Bonjour, MQTT and MacLink are all
verified.

The first-run wizard should answer one question at each step: what is missing, and what should you click next?

## 1. Local Services

Check:

- Node-RED
- Mosquitto
- Hammerspoon
- `macbrain_status_v6.sh`
- Node-RED HTTP endpoints

If Node-RED is unavailable, start it before continuing.

## 2. ESP32 and Network

Check:

- ESP32 online state
- firmware version
- ESP32 IP and RSSI
- MQTT host
- `network_reason`

Use **更换 Wi-Fi / 恢复连接**. The App detects a usable Mac LAN IPv4, chooses online or Setup AP delivery, submits the candidate and verifies ESP32 online, MQTT and MacLink.

If the device is offline, click **连接设备热点** or choose `MacESP32-Setup` from the macOS Wi-Fi menu. The same first-run panel can scan nearby Wi-Fi and complete the write; there is no need to move to another page. See [NETWORK_ONBOARDING.md](NETWORK_ONBOARDING.md).

## 3. Mac Permissions

The app can work without every permission, but some context cards need access:

- Window title: Accessibility / Automation permission
- Calendar: Calendar read permission
- Apple Music / Spotify: app must be installed and running

Spotify not installed is normal. The app skips it and does not show the macOS “Where is Spotify?” prompt.

## 4. Telegram

Fill the bot token, then bind allowed `chat_id`.

By default, unknown chat IDs cannot control the device. Testing mode allows all chats and should only be used temporarily.

## 5. OTA

Query OTA status first. If OTA is unsupported or space is insufficient, use USB flashing. Set an OTA token before regular LAN updates.

## 6. Final Check

Run diagnostics. Continue only when the remaining warnings are understood.
