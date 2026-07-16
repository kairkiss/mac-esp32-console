# v7.1.0-rc2 Plan

`v7.1.0-rc2` is the Wi-Fi migration and recovery release candidate before v7.1 stable. The stable daily baseline remains `v7.0.0`.

## Scope

- Keep Setup AP HTTP responsive while ESP32 retries Wi-Fi.
- Stage candidate Wi-Fi/MQTT settings instead of immediately replacing known-good settings.
- Verify Wi-Fi and MQTT before committing a candidate.
- Keep a recovery hotspot available after wrong credentials or MQTT verification failure.
- Unify first-run and Device-page network onboarding.
- Detect the Mac IPv4 on the target Wi-Fi and use it as MQTT host.
- Add nearby Wi-Fi scan and readable onboarding status.
- Export redacted onboarding state and transition events.

## Confirmed rc1 causes

The rc1 firmware called a blocking Wi-Fi reconnect routine from the main loop. Each failed attempt could hold the loop for about 12 seconds, so `WebServer.handleClient()` ran only briefly between retries. This made `192.168.4.1` appear intermittent even though the AP itself was visible.

rc1 also wrote network settings directly to active Preferences and restarted shortly after accepting `/config`. It had no candidate/known-good separation or end-to-end MQTT verification. Empty passwords were not persisted, so an open network could accidentally retain the previous password. The App exposed online and portal writes as separate engineering controls and selected an IP from the current network, which could be wrong after migration.

## Release-candidate limits

- The App uses the Mac Wi-Fi interface to move between the target network and `MacESP32-Setup`; macOS may still ask for normal local-network or Wi-Fi permission.
- Captive portals and enterprise 802.1X networks are outside this release-candidate flow.
- Setup AP uses the documented fixed password and is intended only for local recovery.
- Real-world router behavior still requires device testing before v7.1 stable.

