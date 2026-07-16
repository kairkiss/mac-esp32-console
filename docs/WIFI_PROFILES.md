# Wi-Fi Profiles

The ESP32 stores up to five profiles in the separate `bkb-wifi-v2` Preferences
namespace. Existing rc2 known-good credentials migrate into the first profile.

Each profile records an ID, SSID, password/open status, enabled flag, priority,
recent-success sequence, failure reason/count, RSSI, source and version. Password
fields never leave Preferences.

## Selection

On boot or disconnect the ESP32 scans asynchronously, matches enabled profiles,
then ranks them by:

1. configured priority;
2. recent successful use;
3. current RSSI;
4. failure penalty.

If a profile fails, the next matched profile is attempted. If none work, BLE
and Setup AP recovery become available. A new candidate is added or updated only
after Wi-Fi association and DHCP succeed; a wrong password does not overwrite
other profiles.

The App can list, enable, disable, reprioritize and delete profiles after a
secure BLE connection. Profile diagnostics are redacted.
