# Bonjour Broker Discovery

The Mac runtime publishes:

- service type: `_mac-esp32-mqtt._tcp`
- instance: `MacESP32Console`
- port: `1883` by default
- TXT: `project=mac-esp32-console`, `protocol=2`, `group=desk1`

Install the persistent LaunchAgent:

```sh
./tools/install_bonjour_runtime.sh
```

Remove it with:

```sh
./tools/uninstall_bonjour_runtime.sh
```

The helper runs `/usr/bin/dns-sd` independently of the App window, and launchd
restarts it after failure or login. Mosquitto must still listen on a LAN-reachable
interface and port.

The ESP32 discovery order is:

1. validated project Bonjour service;
2. configured stable `.local` hostname;
3. last-known IP and port;
4. manual advanced fallback.

`pet/state` reports the method, service instance, hostname, resolved address and
port. A fallback is visible rather than silently presented as Bonjour success.
