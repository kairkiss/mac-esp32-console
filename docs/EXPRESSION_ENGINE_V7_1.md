# Expression Engine v7.1

## What Changed

`v7.0.0` had an Expression Preview: the Mac App calculated an expression and ESP32 showed small overlay hints.

`v7.1.0-alpha3` deepens the Native Expression Engine. ESP32 stores a structured expression hint, draws first-stage native face components, and reports enough state for the App to explain expression behavior:

- eyes
- mouth
- accessory
- motion

The old FaceEngine and SceneEngine are still present. The new engine augments the face scene instead of replacing the whole firmware.

## ExpressionState

The App sends an expression hint through the existing device command path:

```json
{
  "v": 1,
  "action": "mode_hint",
  "mode": "coding",
  "mood": "focus",
  "energy": 70,
  "attention": 90,
  "stress": 30,
  "accessory": "code",
  "motion": "breathe",
  "reason": "front_app Terminal",
  "ttl_ms": 180000,
  "priority": 45,
  "source": "automation"
}
```

No new MQTT topic is required for alpha1.

## Supported Combinations

| Mode | Mood | Accessory | Motion | OLED effect |
| --- | --- | --- | --- | --- |
| coding | focus | code | breathe | focused eyes, cursor/code hint, breathing line |
| music | happy | music | bounce | happy face, notes, slight bounce |
| night | sleepy | moon | slow_blink | sleepy eyes, moon, slow blink |
| networkError | confused | wifi | alert | confused face, Wi-Fi warning, frame flash |
| thermalAlert | hot | heat | alert | stressed hot face, sweat/heat, warning frame |
| ota | thinking | ota | progress | thinking face, update progress cue |

## TTL and Expiry

Expression hints are temporary:

- music: 120 seconds
- coding/focus: 180 seconds
- night/moon: up to 20 minutes
- ota/network/thermal: 120 seconds unless refreshed
- manual test: 60 seconds
- default: 120 seconds

When expired, ESP32 clears accessory and motion, reports `expression_expired=true`, and falls back to the current face mood.

## Display Priority

Expression only affects the face scene. It should not cover:

- OTA update screen
- thermal/network critical scene
- manual text
- Chinese bitmap pages
- console message pages

## Reconnect Cleanup

`v7.1.0-alpha3` clears stale expression state during reconnect-sensitive transitions:

- MQTT reconnect clears the current expression and reports `expression_reason = mqtt_reconnected`.
- Wi-Fi disconnect, MQTT failure and Mac stale states clear normal expressions such as `code`, `music` and `moon`.
- Network, thermal and OTA expressions remain allowed because they represent higher-priority status.
- Command topics are published with `retain=false`; retained command replay is not used for expression hints.
- If the same expression hint arrives twice within 2 seconds, ESP32 ignores the duplicate.
- When TTL expires, accessory and motion return to `none`, and the next face frame is a clean base face.

## Behavior System

Alpha3 connects expression to Mac ecosystem context:

- Developer front apps trigger `focus/code/breathe`.
- Active Now Playing triggers `happy/music/bounce`.
- Music apps that are open but not playing are skipped and explained in Timeline.
- Quiet hours prefer `sleepy/moon/slow_blink`.
- Network, thermal and OTA expressions have higher priority than ordinary automation.

The App tracks last applied expression, last suppressed expression, last transition and priority. ESP32 reports `expression_priority`, `expression_transition` and `expression_last_clear_reason`.

## Telemetry

ESP32 reports:

- `expression_mood`
- `expression_energy`
- `expression_attention`
- `expression_stress`
- `expression_accessory`
- `expression_motion`
- `expression_reason`
- `expression_source`
- `expression_age_ms`
- `expression_ttl_ms`
- `expression_ttl_remaining_ms`
- `expression_expired`
- `expression_priority`
- `expression_transition`
- `expression_last_clear_reason`

## Known Limits

- This is alpha and still uses the existing FaceEngine as the base layer.
- Some motion effects are intentionally minimal.
- Expression is single-device and single-face-scene oriented.
- Complex Chinese and long text remain Mac-rendered bitmap scenes.
