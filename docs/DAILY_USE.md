# Daily Use

With Network V2, saved Wi-Fi profiles are selected by the ESP32 without the App.
The App is needed to add, update, disable, reprioritize or delete a profile. BLE
advertising is normally quiet and is enabled for an App-requested session or
network recovery.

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

Setup AP is for configuration and recovery. Normal manual sessions are time-limited. A Wi-Fi failure opens recovery mode without a timeout so a wrong password does not remove the recovery path. Use **更换 Wi-Fi / 恢复连接** instead of manually editing Portal URL and MQTT Host.

## Quiet Logs

Log panels are not meant to be a live terminal. In v7.1.0-rc2 each page shows a compact log summary by default:

- total logs
- warning count
- error count
- latest important event

Open `显示最近 10 条` only when checking recent activity. Use `导出本板块` or `导出全部` for full logs. Exported logs are redacted before writing to disk.

## Daily Health Summary

Home shows the past hour of normal-use behavior:

- automatic scenes
- suppressed scenes
- errors
- OLED displays
- Telegram commands
- Shortcuts actions
- network changes
- permission warnings

Normal daily use should usually show low error count and a reasonable number of suppressions. Suppressions mean the companion avoided repeating the same scene.
