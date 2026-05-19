# Release Checklist

Before publishing a release:

1. App starts without a “Where is Spotify?” prompt.
2. Home displays version, mode, mood, ESP32 status and next step.
3. ESP32 is online or the offline message is clear.
4. Node-RED endpoint is reachable.
5. MQTT publish/subscribe works.
6. Hammerspoon lock/unlock events update Mac state.
7. Telegram unauthorized chat does not execute device actions.
8. Telegram `/wake` wakes OLED only, not the Mac.
9. Shortcuts `wake` works.
10. Calendar denied state does not crash or spam warnings.
11. Automatic scenes do not spam OLED.
12. Manual action is protected for 30 seconds.
13. OTA status query works.
14. Setup AP does not stay open during normal operation.
15. Diagnostic package contains no Wi-Fi password, Telegram token, OTA token or API key.
16. Release zip can be unzipped and the app can launch.
17. README version is correct.
18. `git status` is clean.
19. Page logs are collapsed by default.
20. Expanded logs show only recent 10 entries.
21. Section and global log export work.
22. Diagnostic package includes structured category logs and redaction note.
23. Home shows one-hour Daily Health Summary.
24. ESP32 expression accessory overlay is visible for at least music/code/wifi/heat/ota hints.

Required commands:

```sh
cd macos/MacESP32Console
swift build
./script/build_and_run.sh --verify
cd ../..
python3 nodered/make_flow_v6_lite.py
~/bin/arduino-cli compile --fqbn esp32:esp32:esp32 esp32/bkb_desk_pet_v6_lite
./tools/package_release.sh 7.0.0-rc2 --dry-run
./tools/package_release.sh 7.0.0-rc2 --force
```
