# Release Checklist

Before publishing a release:

Target for this checklist: `v7.1.0-rc2`.

## v7.1.0-rc3 hard gate

Do not tag or publish rc3 until every applicable item below has real-device
evidence. A check must not be inferred from compile success.

- [ ] A. BLE first provisioning while Mac remains on target Wi-Fi.
- [ ] B. Saved home Wi-Fi to phone hotspot.
- [ ] C. Return from phone hotspot to saved home Wi-Fi without password entry.
- [ ] D. Two visible profiles select by priority/RSSI and can be reprioritized.
- [ ] E. Wrong password reports authentication failure and preserves old profiles.
- [ ] F. Missing SSID reports not found and preserves old profiles.
- [ ] G. MQTT stopped temporarily; Wi-Fi profile remains and recovery succeeds.
- [ ] H. mDNS failure reports fallback method.
- [ ] I. Mac IP change recovers through Bonjour without profile rewrite.
- [ ] J. Saved profiles work while the App is closed.
- [ ] K. Candidate verification interrupted by power loss remains recoverable.
- [ ] L. Setup AP fallback can add a profile and remains responsive.
- [ ] M. Expression, bitmap, Telegram, Shortcuts, OTA and compatibility regression.

Required final evidence: expected SSID, valid ESP32 IP, broker discovery method,
MQTT connected, MacLink `ok`, candidate not pending and phase `completed`.

1. App displays the target release version.
2. ESP32 `fw_version` displays the target release version.
3. App starts without a “Where is Spotify?” prompt.
4. Home displays version, mode, mood, ESP32 status and next step.
5. Node-RED endpoint is reachable.
6. MQTT publish/subscribe works.
7. ESP32 `pet/state` publishes normally.
8. Hammerspoon lock/unlock events update Mac state.
9. Telegram unauthorized chat does not execute device actions.
10. Telegram `/status`, `/device` and `/wake` work.
11. Shortcuts `wake` and `status` work.
12. Calendar denied state does not crash or spam warnings.
13. Automatic scenes do not spam OLED.
14. Manual action is protected for 30 seconds.
15. OTA status query works.
16. Setup AP does not stay open during normal operation.
17. Diagnostic package contains no Wi-Fi password, Telegram token, OTA token or API key.
18. Release zip can be unzipped and the app can launch.
19. README version and images are correct.
20. `package_release.sh --dry-run` passes.
21. `git status` is clean.
22. Page logs are collapsed by default.
23. Expanded logs show only recent 10 entries.
24. Section and global log export work.
25. Diagnostic package includes structured category logs and redaction note.
26. Home shows one-hour Daily Health Summary.
27. ESP32 expression accessory overlay is visible for at least music/code/wifi/heat/ota hints.
28. Expression Daily Health shows applied / skipped / suppressed / cleared counts.
29. Expression Daily Health is based on structured expression events, not only Timeline text matching.
30. Diagnostic package includes `expression_daily_health.json` and structured `expression_events.json`.
31. Expression test presets work: Focus Code, Music Bounce, Night Sleepy, Wi-Fi Alert, Heat Alert, OTA Progress, Idle Calm, Calendar Quiet, Mac Stale and Clear Expression.
32. Coding expression triggers from Codex / Terminal without overlap or OLED artifacts.
33. Apple Music / Spotify open-but-not-playing is explained and does not trigger Music expression.
34. Manual text and bitmap scenes are not covered by expression rendering.
35. Reconnect cleanup leaves no stale expression residue.
36. Setup AP `/status` remains responsive while old Wi-Fi retries continue.
37. Same-network online configuration validates Wi-Fi, MQTT and MacLink.
38. Offline recovery detects `MacESP32-Setup` and submits through `/config`.
39. A wrong password does not overwrite known-good settings or remove Setup AP recovery.
40. The App detects the Mac IPv4 on the target Wi-Fi and writes that MQTT host.
41. `/scan` lists nearby SSIDs/RSSI without exposing passwords.
42. Open Wi-Fi requires an explicit `open_network` choice and clears the saved password.
43. Diagnostic export includes `network_onboarding.json` and `network_transition_events.json`.
44. Existing `/bkb/...` and `/mac-esp32/...` endpoints remain available; command topics retain=false.

Required commands:

```sh
cd macos/MacESP32Console
swift build
./script/build_and_run.sh --verify
cd ../..
python3 nodered/make_flow_v6_lite.py
~/bin/arduino-cli compile --fqbn esp32:esp32:esp32 esp32/bkb_desk_pet_v6_lite
./tools/package_release.sh 7.1.0-rc2 --dry-run
./tools/package_release.sh 7.1.0-rc2 --force
```
