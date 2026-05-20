# v7.1.0-alpha2 Fixes

`v7.1.0-alpha2` is not a large feature release. It is a polish build for the Native Expression Engine alpha.

## Fixed Focus

The main fix is reconnect expression residue:

- Wi-Fi / MQTT reconnect clears stale expression hints.
- Normal expressions such as `code`, `music` and `moon` are suppressed while network state is not `ok`.
- Critical expressions such as `wifi`, `heat` and `ota` are still allowed.
- Duplicate expression hints received within 2 seconds are ignored.
- Expression TTL expiry now clears accessory and motion back to `none`.
- `clear_expression` clears accessory, motion, reason, source and mode without affecting manual text or bitmap scenes.

## MQTT Retain Rule

Command topics must not be retained:

- `bkb/desk1/cmd/device`
- `bkb/desk1/cmd/text`
- `bkb/desk1/cmd/bitmap`
- `bkb/desk1/cmd/bitmap/page`
- `bkb/desk1/cmd/scene`
- `bkb/desk1/cmd/netconfig`
- `bkb/desk1/cmd/ota`

State topics can remain retained where needed.

## Expected Result

After an ESP32 reconnect, OLED should return to a clean base face first. The App or Orchestrator can then send the next fresh `mode_hint`.
