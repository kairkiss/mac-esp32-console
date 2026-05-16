# v7.0.0-beta2 Plan

Theme: Companion Integration Polish.

Beta2 does not add a new product surface. It connects and hardens beta1:

- priority-based Orchestrator candidates
- reliable lock-state trigger from `mac_state.locked`
- 23:30 quiet-hours policy and suppression timeline events
- thermal alert as a high-priority scene
- fuller timeline coverage for OTA, device actions, Telegram and Shortcuts
- remaining DisplayKit widgets wired to test/product paths
- Now Playing duration/position fields
- ESP32 expression hint reporting
- release script Info.plist validation

Known limits:

- ESP32 still maps expression hints lightly; full native ExpressionState rendering is future work.
- Shortcuts complex bitmap scenes still require the Mac app DisplayKit renderer.
- OTA token is LAN hardening, not signed firmware.
