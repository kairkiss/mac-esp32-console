# Telegram Remote Console

Telegram is a small remote control surface for the OLED and device status.

## Setup

1. Create a bot with BotFather.
2. Paste the bot token into the app.
3. Send any command to the bot.
4. The bot replies with your `chat_id` if it is not authorized.
5. Paste that `chat_id` into the app allow-list.

By default, unknown chat IDs cannot execute device actions.

Testing mode allows all chat IDs temporarily. Turn it off after setup.

## Useful Commands

- `/status`: Mac + ESP32 summary
- `/device`: firmware, IP, RSSI, screen, mode, expression and network reason
- `/wake`: wake the OLED screen only; it does not unlock the Mac
- `/screen_off`: turn off OLED
- `/quiet 30`: pause automatic scenes for 30 minutes
- `/repair`: run connection repair from the app path
- `/show text`: show simple text
- `/ask question`: ask DeepSeek if configured

## Troubleshooting

If a command is ignored, check:

- bot token is present
- Telegram polling is running
- chat_id is allow-listed
- device is online
- Node-RED endpoint is reachable
