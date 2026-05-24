# v7.1.0-alpha3 Plan

`v7.1.0-alpha3` is part of the Native Expression Engine alpha line. It is not the stable daily release; `v7.0.0` remains the stable baseline.

## Goal

Connect Mac ecosystem context, Smart Orchestrator decisions and ESP32 native expression behavior into one explainable chain:

Mac Context -> Smart Orchestrator -> Companion Mode -> ExpressionState -> ESP32 Expression Engine -> pet/state -> App Device / Timeline / Logs

## Behavior Targets

- Developer apps such as Codex, Terminal, Xcode, VS Code, Cursor, Arduino and Node-RED trigger focus/code/breathe expression.
- Active Apple Music or Spotify playback triggers happy/music/bounce expression.
- Music apps that are open but not actively playing do not trigger music expression; the App records a skipped/suppressed reason.
- Quiet hours favor sleepy/moon/slow_blink behavior and suppress ordinary refreshes.
- Network, thermal and OTA expression remain higher priority than coding/music/night.
- Manual scenes, Chinese bitmap pages and text scenes are not overridden by expression hints.
- Reconnect cleanup from alpha2 remains in place.

## Explainability

The App records:

- last applied expression
- last suppressed expression
- last transition
- expression priority
- reason/source/TTL from ESP32

Timeline and logs should answer: why this expression was applied, skipped or suppressed.

## Limits

- This is still alpha behavior, not the final native personality system.
- Some transitions are lightweight redraw hints, not full animation blending.
- Real Music/Calendar behavior depends on macOS permissions and app availability.
