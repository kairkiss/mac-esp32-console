# Install

## Bonjour broker discovery

Network V2 requires the Mac runtime to publish the local MQTT broker:

```sh
./tools/install_bonjour_runtime.sh
```

`./tools/deploy_runtime.sh` also installs this helper. Check it with
`./tools/doctor.sh`. This does not expose MQTT to the internet; keep Mosquitto,
Node-RED, OTA and provisioning on a trusted local network.

## What You Need

- macOS 13 or newer
- Node-RED on `http://127.0.0.1:1880`
- Mosquitto MQTT broker
- Hammerspoon
- ESP32 with the Mac-ESP32 firmware
- Optional: Arduino CLI for USB flashing

## Install the App

1. Download the release zip.
2. Unzip it.
3. Move `Mac-esp32控制台.app` to Applications if desired.
4. Open the app.
5. Follow the first-run setup wizard.

## Runtime Pieces

The app is only one part of the system. The local runtime also needs:

- Node-RED flow from `nodered/bkb_desk_pet_v6_lite_flow.json`
- Mac status script from `mac/macbrain_status_v6.sh`
- Hammerspoon bridge from `hammerspoon/hammerspoon_bkb_bridge_v6_lite.lua`
- ESP32 firmware from `esp32/bkb_desk_pet_v6_lite`

Use `tools/doctor.sh` after setup to check the local environment.

## Network Migration

When the router, SSID or Mac LAN address changes, use **更换 Wi-Fi / 恢复连接** in the App. The App detects the target-network Mac address and verifies the device after migration. The recovery AP is `MacESP32-Setup`; detailed behavior is in [NETWORK_ONBOARDING.md](NETWORK_ONBOARDING.md).

## Secrets

Wi-Fi password, Telegram token, DeepSeek key and OTA token are runtime secrets. The app stores them in macOS Keychain. They are not included in release packages or diagnostic exports.
