# Expression Engine v7.1

## What Changed

`v7.0.0` had an Expression Preview: the Mac App calculated an expression and ESP32 showed small overlay hints.

`v7.1.0-rc2` keeps the Native Expression Engine release-candidate behavior while improving Wi-Fi migration and recovery. ESP32 stores a structured expression hint, draws first-stage native face components, and reports enough state for the App to explain expression behavior over long-running use:

- eyes
- mouth
- accessory
- motion

The old FaceEngine and SceneEngine are still present. When an expression is active, ExpressionEngine owns the face layer for that frame so native eyes and mouth do not overlap the legacy FaceEngine drawing.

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

No new MQTT topic is required for rc1.

## Supported Combinations

| Mode | Mood | Accessory | Motion | OLED effect |
| --- | --- | --- | --- | --- |
| coding | focus | code | breathe | focused eyes, cursor/code hint, small gaze drift, breathing line |
| music | happy | music | bounce | happy face, notes, gentle bounce |
| night | sleepy | moon | slow_blink | sleepy eyes, moon, slow blink, quiet footer |
| networkError | confused | wifi | alert | confused face, Wi-Fi/MQTT/Mac hint, stable corner alert |
| thermalAlert | hot | heat | alert | stressed hot face, sweat/heat, low-frequency warning cue |
| ota | thinking | ota | progress | thinking face, update progress cue |
| calendar | focus | calendar | slow_blink | quiet calendar card personality |
| normal | happy | none | breathe | idle calm face with blink/breathe/look-around |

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

## Rendering Isolation

The v7.1 release-candidate line changes expression rendering from overlay to face-layer ownership:

- If expression is active and the current scene is `face`, ExpressionEngine clears the frame and draws the full native expression face.
- The legacy FaceEngine is skipped for that frame, preventing overlapping eyes and mouth.
- Accessories and motion are drawn inside the same clean frame.
- If expression is inactive, expired or blocked by a non-ok network reason, the legacy FaceEngine draws normally.
- Manual text, bitmap, OTA and critical scenes are not affected.

## Reconnect Cleanup

The v7.1 release-candidate line clears stale expression state during reconnect-sensitive transitions:

- MQTT reconnect clears the current expression and reports `expression_reason = mqtt_reconnected`.
- Wi-Fi disconnect, MQTT failure and Mac stale states clear normal expressions such as `code`, `music` and `moon`.
- Network, thermal and OTA expressions remain allowed because they represent higher-priority status.
- Command topics are published with `retain=false`; retained command replay is not used for expression hints.
- If the same expression hint arrives twice within 2 seconds, ESP32 ignores the duplicate.
- When TTL expires, accessory and motion return to `none`, and the next face frame is a clean base face.

## Behavior System

RC1 keeps the reconnect cleanup, face-layer isolation and beta2 daily-use visibility:

- Developer front apps trigger `focus/code/breathe`.
- Active Now Playing triggers `happy/music/bounce`.
- Apple Music / Spotify being open but not playing does not trigger Music expression.
- Music skip/suppression reasons are shown in Timeline, logs and the Automation page.
- Quiet hours prefer `sleepy/moon/slow_blink`.
- Network, thermal and OTA expressions have higher priority than ordinary automation.
- Idle-calm and calendar-quiet test presets are available for hardware observation without changing the daily automation flow.
- Expression Daily Health uses structured App-side expression events for applied, skipped, suppressed and cleared behavior from the last hour.
- Diagnostics export `expression_daily_health.json` and structured `expression_events.json`.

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
- `expression_personality`

## Known Limits

- This is release-candidate work and still uses the existing FaceEngine when no native expression owns the face layer.
- Some motion effects are intentionally minimal.
- Expression is single-device and single-face-scene oriented.
- Complex Chinese and long text remain Mac-rendered bitmap scenes.
- Expression Daily Health is App runtime state and resets when the App restarts.
- v7.1.0-rc2 is a release candidate, not the final v7.1 stable release.
