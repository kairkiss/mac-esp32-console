# Install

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

## Secrets

Wi-Fi password, Telegram token, DeepSeek key and OTA token are runtime secrets. The app stores them in macOS Keychain. They are not included in release packages or diagnostic exports.
