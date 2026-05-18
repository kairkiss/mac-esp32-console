# Daily Use

## Home Page

Home shows:

- App version
- current mode and mood
- ESP32 online status
- current OLED scene
- Mac app and window
- music and calendar context
- permission health
- automation and Telegram state
- OTA security summary
- recent events
- next recommended action

If everything is fine, Home says: `桌面机器人运行正常。`

## Daily Behavior Summary

The app summarizes the last hour:

- automatic scenes
- suppressed scenes
- errors
- OLED sends
- Telegram commands
- network changes
- permission warnings

Suppression is not always bad. It usually means anti-spam rules are preventing repeated OLED updates.

## Automation Rules

Ordinary scenes are rate-limited:

- 60 seconds minimum automatic interval
- 30 seconds manual override grace
- same song: 5 minutes
- same window: 3 minutes
- night ambient: 20 minutes

OTA, thermal alert and network error can still interrupt ordinary scenes.

## Manual Controls

Use Home for common actions:

- wake OLED
- screen off
- focus mode
- night mode
- Mac status dashboard
- repair connection
- pause automation for 30 minutes

## Setup AP

Setup AP is for configuration only. Close it after use.
