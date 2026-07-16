# Network Architecture V2

Network V2 removes target/AP/target Wi-Fi hopping from the normal product flow.

```text
Mac stays on target Wi-Fi
  -> CoreBluetooth discovers MacESP32
  -> encrypted profile write with OLED passkey
  -> ESP32 validates Wi-Fi and DHCP
  -> ESP32 discovers Mac broker through Bonjour
  -> MQTT connects
  -> MacLink becomes fresh
  -> candidate becomes a reusable profile
```

## ESP32 state machine

The firmware uses non-blocking stages: `scanning_profiles`,
`connecting_profile`, `candidate_verifying`, `dhcp_waiting`, `dhcp_ready`,
`discovering_broker`, `mqtt_waiting`, `maclink_waiting`, `completed` and
`all_profiles_failed`.

HTTP, BLE, MQTT, OLED rendering and the Expression Engine continue to run while
network stages advance. A short polling delay may throttle a client, but elapsed
time is never accepted as proof that a network stage succeeded.

## Strict completion

The App and firmware require real evidence:

- Wi-Fi connected to the expected SSID;
- a non-zero, non-link-local DHCP address;
- a recorded broker discovery method and address;
- MQTT connected;
- MacLink `ok`;
- `candidate_pending=false`;
- onboarding phase `completed`.

Submitting a command is not success. Seeing only `pet/state online` is not
success.

## Compatibility

Existing `/bkb/...`, `/mac-esp32/...` endpoints and MQTT command topics remain.
MQTT and Setup AP provisioning are advanced/recovery transports. Command topics
remain non-retained.
