/*
  Mac-esp32 Console Pet Runtime v6 Lite
  ESP32 OLED pet runtime + 5V fan PWM controller.

  Main path:
    Mac Brain -> bkb/desk1/mac/state + heartbeat + pet/config
    ESP32 owns face animation, display policy, fan control, and failsafe.

  Compatibility:
    v5 desired/system, desired/face, desired/display are parsed defensively.
    They are not the primary control path and cannot permanently override v6.

  Hardware safety:
    ESP32 GPIO must NOT drive a 5V fan directly. Use MOSFET/transistor,
    external 5V power, and shared GND. GPIO25 is PWM signal only.
*/

#include <WiFi.h>
#include <WebServer.h>
#include <Preferences.h>
#include <PubSubClient.h>
#include <ArduinoJson.h>
#include <U8g2lib.h>
#include <SPI.h>
#include <Update.h>
#include "mbedtls/base64.h"

// ========================= Config =========================
namespace Config {
const char* WIFI_SSID = "YOUR_WIFI_SSID";
const char* WIFI_PASS = "YOUR_WIFI_PASSWORD";
const char* MQTT_HOST = "192.168.1.100";
const int MQTT_PORT = 1883;
const char* DEVICE_ID = "desk1";
const char* FW_NAME = "MacESP32Console";
const char* FW_VERSION = "v7.1.0-rc3-dev";
const char* CONFIG_AP_SSID = "MacESP32-Setup";
const char* CONFIG_AP_PASS = "macesp32";
const unsigned long CONFIG_PORTAL_TIMEOUT_MS = 10UL * 60UL * 1000UL;
const unsigned long WIFI_CONNECT_TIMEOUT_MS = 15000UL;
const unsigned long WIFI_RETRY_MS = 5000UL;
const unsigned long WIFI_PORTAL_RETRY_MS = 30000UL;
const unsigned long CONFIG_RESTART_DELAY_MS = 1200UL;
const uint8_t PENDING_WIFI_MAX_ATTEMPTS = 2;
const uint8_t PENDING_MQTT_MAX_ATTEMPTS = 5;
const unsigned long PORTAL_SUCCESS_GRACE_MS = 15000UL;

const uint8_t OLED_CS = 33;
const uint8_t OLED_DC = 27;
const uint8_t OLED_RST = 26;

// GPIO25 was BTN2 in v5. v6 Lite disables button interaction, so it is free for fan PWM.
const uint8_t FAN_PWM_PIN = 25;
const uint8_t FAN_PWM_CHANNEL = 0;
const uint32_t FAN_PWM_FREQ = 25000;
const uint8_t FAN_PWM_BITS = 8;

// Mac telemetry can pause briefly under high CPU load. Keep the pet online through
// short Mac-side stalls, but still enter failsafe if the Mac is quiet for longer.
const unsigned long MAC_STATE_STALE_MS = 45000;
const unsigned long MAC_LONG_OFFLINE_MS = 180000;
const unsigned long HEARTBEAT_STALE_MS = 45000;
const unsigned long PET_STATE_MS = 10000;
const unsigned long TELEMETRY_MS = 30000;
const unsigned long LEGACY_ONLINE_MS = 5000;
const unsigned long FACE_FRAME_MS = 130;
const unsigned long FAN_UPDATE_MS = 200;
const unsigned long COMPAT_VIEW_MS = 6000;
const unsigned long SCENE_DEFAULT_MS = 5000;
const unsigned long MIN_BITMAP_PAGE_MS = 6000;
const unsigned long SLEEP_SCREEN_OFF_MS = 20UL * 60UL * 1000UL;
const unsigned long IDLE_SLEEPY_S = 10UL * 60UL;
const unsigned long MOOD_HOLD_MS = 1200;
const unsigned long HOT_COOLDOWN_MS = 30000;
const size_t BITMAP_1BPP_BYTES = 128 * 64 / 8;
const uint8_t MAX_BITMAP_PAGES = 8;

struct CurvePoint { int temp; int pct; };
const CurvePoint DEFAULT_FAN_CURVE[] = {
  {45, 0}, {55, 25}, {65, 40}, {75, 65}, {85, 85}, {95, 100}
};
const size_t FAN_CURVE_LEN = sizeof(DEFAULT_FAN_CURVE) / sizeof(DEFAULT_FAN_CURVE[0]);
}

// ========================= Shared Types =========================
enum Mood {
  MOOD_NORMAL,
  MOOD_HAPPY,
  MOOD_FOCUS,
  MOOD_BUSY,
  MOOD_POWER,
  MOOD_HOT,
  MOOD_IDLE,
  MOOD_SLEEPY,
  MOOD_SLEEP,
  MOOD_OFFLINE,
  MOOD_THINKING,
  MOOD_READING,
  MOOD_REPLYING,
  MOOD_CONFUSED
};

const char* moodName(Mood mood) {
  switch (mood) {
    case MOOD_NORMAL: return "normal";
    case MOOD_HAPPY: return "happy";
    case MOOD_FOCUS: return "focus";
    case MOOD_BUSY: return "busy";
    case MOOD_POWER: return "power";
    case MOOD_HOT: return "hot";
    case MOOD_IDLE: return "idle";
    case MOOD_SLEEPY: return "sleepy";
    case MOOD_SLEEP: return "sleep";
    case MOOD_OFFLINE: return "offline";
    case MOOD_THINKING: return "thinking";
    case MOOD_READING: return "reading";
    case MOOD_REPLYING: return "replying";
    case MOOD_CONFUSED: return "confused";
  }
  return "happy";
}

// ========================= NetworkConfig =========================
class NetworkConfig {
public:
  String wifiSsid = Config::WIFI_SSID;
  String wifiPass = Config::WIFI_PASS;
  String mqttHost = Config::MQTT_HOST;
  int mqttPort = Config::MQTT_PORT;
  String knownGoodSsid = Config::WIFI_SSID;
  String knownGoodPass = Config::WIFI_PASS;
  String knownGoodMqttHost = Config::MQTT_HOST;
  int knownGoodMqttPort = Config::MQTT_PORT;
  String brokerHostname = "";
  String lastCandidateSsid = "";
  String lastApplyResult = "none";
  String lastApplyError = "";
  String lastSuccessfulTransition = "";
  bool pending = false;

  void begin() {
    prefs.begin("bkb-net", false);
    knownGoodSsid = prefs.getString("ssid", Config::WIFI_SSID);
    knownGoodPass = prefs.getString("pass", Config::WIFI_PASS);
    knownGoodMqttHost = prefs.getString("mqtt", Config::MQTT_HOST);
    knownGoodMqttPort = prefs.getInt("port", Config::MQTT_PORT);
    brokerHostname = prefs.getString("broker_host", "");
    if (knownGoodMqttHost.length() == 0) {
      knownGoodMqttHost = Config::MQTT_HOST;
      prefs.putString("mqtt", knownGoodMqttHost);
    }
    if (knownGoodSsid.length() == 0) {
      knownGoodSsid = Config::WIFI_SSID;
      prefs.putString("ssid", knownGoodSsid);
    }
    lastCandidateSsid = prefs.getString("last_cand", "");
    lastApplyResult = prefs.getString("last_result", "none");
    lastApplyError = prefs.getString("last_error", "");
    lastSuccessfulTransition = prefs.getString("last_success", "");
    pending = prefs.getBool("pending", false);
    if (pending) {
      wifiSsid = prefs.getString("cand_ssid", knownGoodSsid);
      wifiPass = prefs.getString("cand_pass", knownGoodPass);
      mqttHost = prefs.getString("cand_mqtt", knownGoodMqttHost);
      mqttPort = prefs.getInt("cand_port", knownGoodMqttPort);
      if (wifiSsid.length() == 0 || mqttHost.length() == 0) {
        clearPending("invalid_pending_config");
        loadKnownGood();
      }
    } else {
      loadKnownGood();
    }
  }

  bool stageCandidate(const String& ssid, const String& pass, const String& host, int port) {
    if (ssid.length() == 0 || host.length() == 0 || port <= 0 || port > 65535) return false;
    wifiSsid = ssid;
    wifiPass = pass;
    mqttHost = host;
    mqttPort = port;
    pending = true;
    lastCandidateSsid = ssid;
    lastApplyResult = "pending";
    lastApplyError = "";
    prefs.putString("cand_ssid", wifiSsid);
    prefs.putString("cand_pass", wifiPass);
    prefs.putString("cand_mqtt", mqttHost);
    prefs.putInt("cand_port", mqttPort);
    prefs.putString("last_cand", lastCandidateSsid);
    prefs.putString("last_result", lastApplyResult);
    prefs.putString("last_error", "");
    prefs.putBool("pending", true);
    return true;
  }

  void commitCandidate(const String& transition) {
    if (!pending) return;
    knownGoodSsid = wifiSsid;
    knownGoodPass = wifiPass;
    knownGoodMqttHost = mqttHost;
    knownGoodMqttPort = mqttPort;
    prefs.putString("ssid", knownGoodSsid);
    prefs.putString("pass", knownGoodPass);
    prefs.putString("mqtt", knownGoodMqttHost);
    prefs.putInt("port", knownGoodMqttPort);
    lastApplyResult = "success";
    lastApplyError = "";
    lastSuccessfulTransition = transition;
    prefs.putString("last_result", lastApplyResult);
    prefs.putString("last_error", "");
    prefs.putString("last_success", lastSuccessfulTransition);
    clearCandidateKeys();
  }

  void rollbackCandidate(const String& error) {
    lastCandidateSsid = wifiSsid;
    lastApplyResult = "failed";
    lastApplyError = error;
    prefs.putString("last_cand", lastCandidateSsid);
    prefs.putString("last_result", lastApplyResult);
    prefs.putString("last_error", lastApplyError);
    clearCandidateKeys();
    loadKnownGood();
  }

  void recordActiveFailure(const String& error) {
    lastApplyResult = "recovery_required";
    lastApplyError = error;
    prefs.putString("last_result", lastApplyResult);
    prefs.putString("last_error", lastApplyError);
  }

  bool usingOpenNetwork() const {
    return wifiPass.length() == 0;
  }

  void rememberBroker(const String& host, int port, const String& stableHost = "") {
    if (host.length()) {
      mqttHost = host;
      mqttPort = port;
      knownGoodMqttHost = host;
      knownGoodMqttPort = port;
      prefs.putString("mqtt", host);
      prefs.putInt("port", port);
    }
    if (stableHost.length()) {
      brokerHostname = stableHost;
      prefs.putString("broker_host", brokerHostname);
    }
  }

  void retireLegacyPending() {
    if (!pending) return;
    clearCandidateKeys();
    loadKnownGood();
  }

private:
  Preferences prefs;

  void loadKnownGood() {
    wifiSsid = knownGoodSsid;
    wifiPass = knownGoodPass;
    mqttHost = knownGoodMqttHost;
    mqttPort = knownGoodMqttPort;
  }

  void clearPending(const String& error) {
    pending = false;
    prefs.putBool("pending", false);
    if (error.length()) {
      lastApplyResult = "failed";
      lastApplyError = error;
      prefs.putString("last_result", lastApplyResult);
      prefs.putString("last_error", lastApplyError);
    }
  }

  void clearCandidateKeys() {
    clearPending("");
    prefs.remove("cand_ssid");
    prefs.remove("cand_pass");
    prefs.remove("cand_mqtt");
    prefs.remove("cand_port");
  }
};

// ========================= DisplayEngine =========================
class DisplayEngine {
public:
  U8G2_SSD1309_128X64_NONAME0_F_4W_HW_SPI oled;
  bool screenOn = true;
  bool textMode = false;
  String text[4] = {"Mac-esp32", "v6 Lite", "Booting", ""};

  DisplayEngine() : oled(U8G2_R0, Config::OLED_CS, Config::OLED_DC, Config::OLED_RST) {}

  void begin() {
    oled.begin();
    oled.setFont(u8g2_font_6x12_tr);
    drawText("Mac-esp32", "v6 Lite", "Starting", "ESP32");
  }

  void setScreen(bool on) {
    if (screenOn == on) return;
    screenOn = on;
    if (!screenOn) clear();
  }

  void clear() {
    oled.clearBuffer();
    oled.sendBuffer();
  }

  void drawText(const String& l0, const String& l1, const String& l2, const String& l3) {
    textMode = true;
    text[0] = fit16(l0); text[1] = fit16(l1); text[2] = fit16(l2); text[3] = fit16(l3);
    if (!screenOn) return;
    oled.clearBuffer();
    oled.setFont(u8g2_font_6x12_tr);
    oled.drawStr(0, 12, text[0].c_str());
    oled.drawStr(0, 28, text[1].c_str());
    oled.drawStr(0, 44, text[2].c_str());
    oled.drawStr(0, 60, text[3].c_str());
    oled.sendBuffer();
  }

  void drawConsoleText(const String& body, const String& style) {
    textMode = true;
    if (!screenOn) return;
    oled.clearBuffer();
    oled.setFont(u8g2_font_6x12_tr);

    int left = 0;
    int top = 0;
    int maxChars = 20;
    int maxLines = 5;
    if (style == "bubble") {
      oled.drawRFrame(2, 3, 124, 58, 6);
      left = 8;
      top = 13;
      maxChars = 18;
      maxLines = 4;
    } else if (style == "caption") {
      oled.drawHLine(0, 48, 128);
      left = 0;
      top = 12;
      maxChars = 20;
      maxLines = 3;
    } else {
      left = 0;
      top = 12;
      maxChars = 20;
      maxLines = 5;
    }

    String remaining = body;
    remaining.replace("\r", "");
    int y = top;
    for (int line = 0; line < maxLines && remaining.length() > 0; line++) {
      int newline = remaining.indexOf('\n');
      String chunk = newline >= 0 ? remaining.substring(0, newline) : remaining;
      if (chunk.length() > maxChars) chunk = chunk.substring(0, maxChars);
      oled.drawStr(left, y, chunk.c_str());
      int consumed = chunk.length();
      if (newline >= 0 && newline < consumed + 1) consumed = newline + 1;
      remaining = remaining.substring(min((int)remaining.length(), consumed));
      if (remaining.startsWith("\n")) remaining.remove(0, 1);
      y += 12;
    }
    oled.sendBuffer();
  }

  void drawBitmap1bpp(const uint8_t* bitmap) {
    textMode = false;
    if (!screenOn) return;
    oled.clearBuffer();
    for (uint8_t y = 0; y < 64; y++) {
      for (uint8_t x = 0; x < 128; x++) {
        size_t idx = (size_t)y * 16 + (x >> 3);
        if (bitmap[idx] & (1 << (x & 7))) oled.drawPixel(x, y);
      }
    }
    oled.sendBuffer();
  }

  void beginFaceFrame() {
    textMode = false;
    if (!screenOn) return;
    oled.clearBuffer();
  }

  void endFaceFrame() {
    if (!screenOn) return;
    oled.sendBuffer();
  }

private:
  String fit16(const String& s) {
    return s.length() <= 16 ? s : s.substring(0, 16);
  }
};

#include "NetworkArchitectureV2.h"

// ========================= MacLink =========================
class MacLink {
public:
  bool locked = true;
  bool online = false;
  int idleS = 0;
  int cpuPct = 0;
  int memPct = 0;
  int tempC = -1;
  String app = "Unknown";
  String timeText = "--:--";
  String modeHint = "";
  unsigned long lastStateMs = 0;
  unsigned long lastHeartbeatMs = 0;

  void handleState(JsonDocument& doc) {
    online = doc["online"] | true;
    locked = doc["locked"] | locked;
    idleS = constrain((int)(doc["idle_s"] | idleS), 0, 86400);
    cpuPct = constrain((int)(doc["cpu_pct"] | cpuPct), 0, 100);
    memPct = constrain((int)(doc["mem_pct"] | memPct), 0, 100);
    if (doc["temp_c"].is<int>()) tempC = constrain((int)doc["temp_c"], 0, 120);
    else tempC = -1;
    app = doc["app"].is<const char*>() ? String(doc["app"].as<const char*>()) : app;
    timeText = doc["time"].is<const char*>() ? String(doc["time"].as<const char*>()) : timeText;
    modeHint = doc["mode_hint"].is<const char*>() ? String(doc["mode_hint"].as<const char*>()) : "";
    lastStateMs = millis();
    lastHeartbeatMs = millis();
  }

  void handleHeartbeat(JsonDocument& doc) {
    online = doc["online"] | true;
    lastHeartbeatMs = millis();
  }

  bool hasState() const { return lastStateMs > 0; }
  bool stateFresh() const { return hasState() && millis() - lastStateMs <= Config::MAC_STATE_STALE_MS; }
  bool heartbeatFresh() const { return lastHeartbeatMs > 0 && millis() - lastHeartbeatMs <= Config::HEARTBEAT_STALE_MS; }
  bool macAvailable() const { return online && (stateFresh() || heartbeatFresh()); }
  bool longOffline() const { return !hasState() || millis() - lastStateMs > Config::MAC_LONG_OFFLINE_MS; }
  bool tempValid() const { return tempC >= 10 && tempC <= 110 && stateFresh(); }
  unsigned long stateAgeMs() const { return hasState() ? millis() - lastStateMs : 0xFFFFFFFF; }
};

// ========================= Runtime Config =========================
class RuntimeConfig {
public:
  bool lockedScreenOff = true;
  bool offlineFace = true;
  bool nightIdleOff = true;
  unsigned long sleepScreenOffMs = Config::SLEEP_SCREEN_OFF_MS;
  String fanMode = "auto";
  int offlinePct = 20;
  int failsafePct = 80;
  Config::CurvePoint curve[8];
  size_t curveLen = Config::FAN_CURVE_LEN;

  void begin() {
    for (size_t i = 0; i < Config::FAN_CURVE_LEN; i++) curve[i] = Config::DEFAULT_FAN_CURVE[i];
  }

  void apply(JsonDocument& doc) {
    JsonObject screen = doc["screen"];
    if (!screen.isNull()) {
      if (screen["locked"].is<const char*>()) lockedScreenOff = String(screen["locked"].as<const char*>()) == "off";
      if (screen["offline"].is<const char*>()) offlineFace = String(screen["offline"].as<const char*>()) == "face";
      if (screen["night_idle"].is<const char*>()) nightIdleOff = String(screen["night_idle"].as<const char*>()) == "off";
      if (screen["sleep_screen_off_ms"].is<unsigned long>()) {
        sleepScreenOffMs = constrain((unsigned long)screen["sleep_screen_off_ms"], 5000UL, Config::SLEEP_SCREEN_OFF_MS);
      }
    }
    JsonObject fan = doc["fan"];
    if (!fan.isNull()) {
      if (fan["mode"].is<const char*>()) fanMode = fan["mode"].as<const char*>();
      offlinePct = constrain((int)(fan["offline_pct"] | offlinePct), 0, 100);
      failsafePct = constrain((int)(fan["failsafe_pct"] | failsafePct), 0, 100);
      JsonArray arr = fan["curve"].as<JsonArray>();
      if (!arr.isNull()) {
        size_t n = 0;
        for (JsonVariant p : arr) {
          if (n >= 8 || !p.is<JsonArray>()) continue;
          JsonArray pair = p.as<JsonArray>();
          curve[n++] = { (int)(pair[0] | 0), constrain((int)(pair[1] | 0), 0, 100) };
        }
        if (n >= 2) curveLen = n;
      }
    }
  }
};

// ========================= FaceEngine =========================
class FaceEngine {
public:
  Mood mood = MOOD_SLEEP;
  Mood targetMood = MOOD_SLEEP;
  int intensity = 10;
  unsigned long step = 0;
  unsigned long moodSinceMs = 0;
  unsigned long lastHotMs = 0;
  int priority = 30;
  String reason = "boot";

  void updateDecision(const MacLink& mac, const RuntimeConfig& cfg, Mood sceneMood = MOOD_NORMAL, bool sceneActive = false) {
    Mood next = MOOD_NORMAL;
    int nextIntensity = 20;
    int nextPriority = 10;
    String nextReason = "normal";
    unsigned long now = millis();

    if (mac.tempValid() && mac.tempC >= 78) {
      next = MOOD_HOT;
      nextIntensity = map(constrain(mac.tempC, 78, 100), 78, 100, 65, 100);
      nextPriority = 100;
      nextReason = "hot_temp";
      lastHotMs = now;
    } else if (now - lastHotMs < Config::HOT_COOLDOWN_MS && mac.tempValid() && mac.tempC >= 70) {
      next = MOOD_HOT;
      nextIntensity = 60;
      nextPriority = 95;
      nextReason = "hot_cooldown";
    } else if (!mac.macAvailable()) {
      next = MOOD_OFFLINE;
      nextIntensity = mac.longOffline() ? 20 : 55;
      nextPriority = 80;
      nextReason = mac.longOffline() ? "mac_offline_long" : "mac_state_stale";
    } else if (mac.locked) {
      next = MOOD_SLEEP;
      nextIntensity = 10;
      nextPriority = 75;
      nextReason = "mac_locked";
    } else if (cfg.nightIdleOff && isNight(mac.timeText) && mac.idleS >= (int)Config::IDLE_SLEEPY_S) {
      next = MOOD_SLEEPY;
      nextIntensity = 12;
      nextPriority = 60;
      nextReason = "night_idle";
    } else if (sceneActive && (sceneMood == MOOD_THINKING || sceneMood == MOOD_READING || sceneMood == MOOD_REPLYING)) {
      next = sceneMood;
      nextIntensity = 55;
      nextPriority = 55;
      nextReason = moodName(sceneMood);
    } else if (mac.cpuPct >= 88 || mac.memPct >= 92) {
      next = MOOD_POWER;
      nextIntensity = max(mac.cpuPct, mac.memPct);
      nextPriority = 45;
      nextReason = "load_power";
    } else if (mac.cpuPct >= 65 || mac.memPct >= 78) {
      next = MOOD_BUSY;
      nextIntensity = max(mac.cpuPct, mac.memPct);
      nextPriority = 40;
      nextReason = "load_busy";
    } else if (mac.idleS >= (int)Config::IDLE_SLEEPY_S) {
      next = MOOD_SLEEPY;
      nextIntensity = 18;
      nextPriority = 35;
      nextReason = "idle_10m";
    } else if (mac.idleS >= 180) {
      next = MOOD_IDLE;
      nextIntensity = 20;
      nextPriority = 25;
      nextReason = "idle";
    } else if (isDevApp(mac.app) || String(mac.modeHint) == "focus" || mac.cpuPct >= 35) {
      next = MOOD_FOCUS;
      nextIntensity = max(35, mac.cpuPct);
      nextPriority = 20;
      nextReason = "dev_focus";
    } else {
      next = MOOD_HAPPY;
      nextIntensity = max(15, mac.cpuPct);
      nextPriority = 10;
      nextReason = "active_happy";
    }

    if (next != targetMood) {
      targetMood = next;
    }
    if (next != mood && (now - moodSinceMs >= Config::MOOD_HOLD_MS || nextPriority > priority)) {
      mood = next;
      step = 0;
      moodSinceMs = now;
    }
    intensity = constrain(nextIntensity, 0, 100);
    priority = nextPriority;
    reason = nextReason;
  }

  bool isSleepFamily() const {
    return mood == MOOD_SLEEP || mood == MOOD_SLEEPY || mood == MOOD_OFFLINE;
  }

  void draw(DisplayEngine& display) {
    if (!display.screenOn) return;
    display.beginFaceFrame();
    U8G2& o = display.oled;
    int bob = (step % 18 < 9) ? 0 : 1;
    bool blink = isBlinkFrame();
    int cy = 24 + bob;

    if (step < 4) drawWakeBlink(o, step);
    else {
      switch (mood) {
        case MOOD_NORMAL: drawNormal(o, bob, blink); break;
        case MOOD_HAPPY: drawHappy(o, bob, blink); break;
        case MOOD_FOCUS: drawFocus(o, blink); break;
        case MOOD_BUSY: drawBusy(o, blink); break;
        case MOOD_POWER: drawPower(o); break;
        case MOOD_HOT: drawHot(o, blink); break;
        case MOOD_IDLE: drawIdle(o, cy, blink); break;
        case MOOD_SLEEPY: drawSleepy(o, cy); break;
        case MOOD_SLEEP: drawSleep(o, cy); break;
        case MOOD_OFFLINE: drawOffline(o); break;
        case MOOD_THINKING: drawThinking(o, blink); break;
        case MOOD_READING: drawReading(o, blink); break;
        case MOOD_REPLYING: drawReplying(o, blink); break;
        case MOOD_CONFUSED: drawConfused(o); break;
      }
    }

    display.endFaceFrame();
    step++;
  }

private:
  bool isNight(const String& t) const {
    if (t.length() < 2) return false;
    int h = t.substring(0, 2).toInt();
    return h >= 23 || h < 8;
  }

  bool isDevApp(const String& app) const {
    String a = app;
    a.toLowerCase();
    return a.indexOf("terminal") >= 0 || a.indexOf("code") >= 0 || a.indexOf("xcode") >= 0 ||
           a.indexOf("arduino") >= 0 || a.indexOf("node-red") >= 0 || a.indexOf("codex") >= 0;
  }

  bool isBlinkFrame() const {
    int period = (mood == MOOD_FOCUS || mood == MOOD_BUSY || mood == MOOD_POWER) ? 28 : 42;
    return step % period == 0 || step % period == 1;
  }

  void closedEyes(U8G2& o, int y) {
    o.drawLine(28, y, 52, y);
    o.drawLine(76, y, 100, y);
  }

  void softEyes(U8G2& o, int y, int dx) {
    o.drawRFrame(28, y - 10, 24, 18, 6);
    o.drawRFrame(76, y - 10, 24, 18, 6);
    o.drawDisc(40 + dx, y, 3);
    o.drawDisc(88 + dx, y, 3);
  }

  void halfEyes(U8G2& o, int y, int dx) {
    o.drawLine(28, y - 3, 52, y - 3);
    o.drawLine(30, y + 4, 50, y + 4);
    o.drawLine(76, y - 3, 100, y - 3);
    o.drawLine(78, y + 4, 98, y + 4);
    o.drawDisc(40 + dx, y + 2, 2);
    o.drawDisc(88 + dx, y + 2, 2);
  }

  void happyEyes(U8G2& o, int y) {
    o.drawLine(28, y + 7, 34, y);
    o.drawLine(34, y, 46, y);
    o.drawLine(46, y, 52, y + 7);
    o.drawLine(76, y + 7, 82, y);
    o.drawLine(82, y, 94, y);
    o.drawLine(94, y, 100, y + 7);
  }

  void smile(U8G2& o, int big) {
    if (big) {
      o.drawLine(44, 42, 50, 50);
      o.drawLine(50, 50, 58, 54);
      o.drawLine(58, 54, 70, 54);
      o.drawLine(70, 54, 78, 50);
      o.drawLine(78, 50, 84, 42);
    } else {
      o.drawLine(56, 47, 63, 50);
      o.drawLine(63, 50, 72, 47);
    }
  }

  void sweat(U8G2& o) {
    int fall = step % 8;
    o.drawLine(108, 12 + fall, 113, 22 + fall);
    o.drawLine(113, 22 + fall, 108, 28 + fall);
  }

  void drawWakeBlink(U8G2& o, unsigned long phase) {
    int y = 25;
    if (phase < 2) closedEyes(o, y);
    else {
      o.drawLine(28, y - 3, 52, y - 3);
      o.drawLine(76, y - 3, 100, y - 3);
      o.drawPixel(40, y);
      o.drawPixel(88, y);
    }
  }

  void drawNormal(U8G2& o, int bob, bool blink) {
    if (blink) closedEyes(o, 25 + bob);
    else softEyes(o, 24 + bob, 0);
    smile(o, 0);
  }

  void drawSleep(U8G2& o, int cy) {
    closedEyes(o, cy);
    o.drawLine(55, 46, 73, 46);
    o.setFont(u8g2_font_6x12_tr);
    if (step % 20 < 10) o.drawStr(94, 53, "zZ");
    else o.drawStr(100, 48, "z");
  }

  void drawSleepy(U8G2& o, int cy) {
    halfEyes(o, cy, -1);
    o.drawLine(55, 48, 73, 48);
    o.setFont(u8g2_font_6x12_tr);
    if (step % 36 < 18) o.drawStr(101, 58, "...");
  }

  void drawHappy(U8G2& o, int bob, bool blink) {
    if (blink) closedEyes(o, 25 + bob);
    else happyEyes(o, 20 + bob);
    smile(o, intensity > 25);
    if (step % 12 < 6) {
      o.drawPixel(20, 14); o.drawPixel(108, 15); o.drawPixel(18, 17);
      o.drawLine(112, 8, 112, 12); o.drawLine(110, 10, 114, 10);
    }
  }

  void drawFocus(U8G2& o, bool blink) {
    if (blink) closedEyes(o, 25);
    else {
      o.drawLine(28, 20, 52, 20);
      o.drawLine(32, 29, 48, 29);
      o.drawLine(76, 20, 100, 20);
      o.drawLine(80, 29, 96, 29);
      o.drawDisc(42, 25, 2); o.drawDisc(90, 25, 2);
    }
    o.drawLine(53, 48, 75, 48);
    o.drawLine(15, 15, 24, 16); o.drawLine(104, 16, 113, 15);
  }

  void drawBusy(U8G2& o, bool blink) {
    int shake = (step % 6 == 0) ? 1 : 0;
    if (blink) closedEyes(o, 25);
    else {
      o.drawLine(29, 28 + shake, 51, 20 + shake);
      o.drawLine(77, 20 + shake, 99, 28 + shake);
      o.drawDisc(40, 28 + shake, 2); o.drawDisc(88, 28 + shake, 2);
    }
    o.drawLine(56, 49, 72, 44);
    if (intensity > 70) sweat(o);
  }

  void drawPower(U8G2& o) {
    int shake = (step % 2) ? 1 : -1;
    int y = 24 + shake;
    o.drawLine(27, y - 7, 52, y + 3);
    o.drawLine(29, y + 4, 50, y - 4);
    o.drawLine(76, y + 3, 101, y - 7);
    o.drawLine(78, y - 4, 99, y + 4);
    o.drawFrame(45, 40 + shake, 38, 14);
    o.drawLine(45, 47 + shake, 83, 47 + shake);
    o.drawLine(54, 40 + shake, 54, 54 + shake);
    o.drawLine(64, 40 + shake, 64, 54 + shake);
    o.drawLine(74, 40 + shake, 74, 54 + shake);
    sweat(o);
  }

  void drawIdle(U8G2& o, int cy, bool blink) {
    if (blink) closedEyes(o, cy);
    else {
      int dx = (step % 34 < 17) ? -4 : 4;
      softEyes(o, cy, dx);
    }
    if (step % 44 < 22) smile(o, 0);
    else o.drawLine(54, 48, 74, 48);
  }

  void drawHot(U8G2& o, bool blink) {
    int wave = (step % 4 < 2) ? 0 : 1;
    if (blink) closedEyes(o, 25);
    else {
      o.drawCircle(40, 24, 8);
      o.drawCircle(88, 24, 8);
      o.drawDisc(40, 27, 2);
      o.drawDisc(88, 27, 2);
    }
    o.drawLine(52, 49, 58, 45 + wave);
    o.drawLine(58, 45 + wave, 66, 49);
    o.drawLine(66, 49, 74, 45 + wave);
    sweat(o);
    o.drawLine(18, 13, 22, 20); o.drawLine(24, 13, 20, 20);
    o.drawLine(106, 12, 110, 19); o.drawLine(113, 12, 109, 19);
  }

  void drawOffline(U8G2& o) {
    int dx = (step % 28 < 14) ? -2 : 2;
    halfEyes(o, 24, dx);
    o.drawLine(54, 49, 74, 49);
    o.setFont(u8g2_font_6x12_tr);
    o.drawStr(47, 62, "offline");
    o.drawCircle(112, 16, 6); o.drawLine(108, 20, 116, 12);
  }

  void drawThinking(U8G2& o, bool blink) {
    if (blink) closedEyes(o, 25);
    else softEyes(o, 24, (step % 24 < 12) ? -2 : 2);
    o.drawLine(56, 49, 72, 49);
    int dots = (step / 5) % 4;
    for (int i = 0; i < dots; i++) o.drawDisc(53 + i * 10, 57, 2);
  }

  void drawReading(U8G2& o, bool blink) {
    if (blink) closedEyes(o, 24);
    else {
      o.drawRFrame(26, 15, 28, 18, 5); o.drawRFrame(74, 15, 28, 18, 5);
      o.drawDisc(45, 25, 2); o.drawDisc(93, 25, 2);
    }
    o.drawRFrame(46, 42, 36, 15, 3);
    o.drawLine(51, 47, 77, 47); o.drawLine(51, 52, 70, 52);
  }

  void drawReplying(U8G2& o, bool blink) {
    if (blink) closedEyes(o, 24);
    else happyEyes(o, 20);
    smile(o, 1);
    o.drawRFrame(82, 42, 34, 15, 4);
    o.drawLine(89, 48, 108, 48);
  }

  void drawConfused(U8G2& o) {
    o.drawCircle(40, 24, 8); o.drawLine(36, 20, 44, 28);
    o.drawCircle(88, 24, 8); o.drawDisc(88, 24, 2);
    o.drawLine(56, 49, 72, 51);
    o.setFont(u8g2_font_6x12_tr); o.drawStr(108, 16, "?");
  }
};

// ========================= FanController =========================
class FanController {
public:
  int fanPct = 0;
  int targetPct = 0;
  unsigned long lastUpdateMs = 0;
  unsigned long spinUntilMs = 0;

  void begin() {
#if defined(ESP_ARDUINO_VERSION_MAJOR) && ESP_ARDUINO_VERSION_MAJOR >= 3
    ledcAttach(Config::FAN_PWM_PIN, Config::FAN_PWM_FREQ, Config::FAN_PWM_BITS);
#else
    ledcSetup(Config::FAN_PWM_CHANNEL, Config::FAN_PWM_FREQ, Config::FAN_PWM_BITS);
    ledcAttachPin(Config::FAN_PWM_PIN, Config::FAN_PWM_CHANNEL);
#endif
    writePct(0);
  }

  void update(const MacLink& mac, const RuntimeConfig& cfg, bool mqttConnected) {
    unsigned long now = millis();
    if (now - lastUpdateMs < Config::FAN_UPDATE_MS) return;
    lastUpdateMs = now;

    targetPct = decideTarget(mac, cfg, mqttConnected);

    if (targetPct > 0 && fanPct == 0 && spinUntilMs == 0) {
      spinUntilMs = now + 700;
      writePct(100);
      return;
    }
    if (spinUntilMs && now < spinUntilMs) {
      writePct(100);
      return;
    }
    spinUntilMs = 0;

    if (fanPct < targetPct) fanPct = min(targetPct, fanPct + 4);
    else if (fanPct > targetPct) fanPct = max(targetPct, fanPct - 3);
    writePct(fanPct);
  }

private:
  int decideTarget(const MacLink& mac, const RuntimeConfig& cfg, bool mqttConnected) {
    if (cfg.fanMode == "off") return 0;
    if (cfg.fanMode == "manual") return cfg.offlinePct;

    if (!mqttConnected && !mac.longOffline()) return cfg.failsafePct;
    if (!mac.macAvailable()) return mac.longOffline() ? cfg.offlinePct : cfg.failsafePct;
    if (!mac.stateFresh()) return cfg.failsafePct;

    if (mac.tempValid()) return fromCurve(mac.tempC, cfg);
    return cpuFallback(mac.cpuPct, cfg);
  }

  int fromCurve(int temp, const RuntimeConfig& cfg) {
    if (cfg.curveLen == 0) return 0;
    if (temp < cfg.curve[0].temp) return cfg.curve[0].pct;
    for (size_t i = 1; i < cfg.curveLen; i++) {
      if (temp < cfg.curve[i].temp) return cfg.curve[i].pct;
    }
    return cfg.curve[cfg.curveLen - 1].pct;
  }

  int cpuFallback(int cpu, const RuntimeConfig& cfg) {
    if (cpu >= 90) return max(75, cfg.failsafePct);
    if (cpu >= 75) return 65;
    if (cpu >= 60) return 45;
    if (cpu >= 40) return 25;
    return 0;
  }

  void writePct(int pct) {
    pct = constrain(pct, 0, 100);
    fanPct = pct;
    int duty = map(pct, 0, 100, 0, 255);
#if defined(ESP_ARDUINO_VERSION_MAJOR) && ESP_ARDUINO_VERSION_MAJOR >= 3
    ledcWrite(Config::FAN_PWM_PIN, duty);
#else
    ledcWrite(Config::FAN_PWM_CHANNEL, duty);
#endif
  }
};

// ========================= SceneEngine =========================
enum SceneKind {
  SCENE_FACE,
  SCENE_TEXT,
  SCENE_BITMAP,
  SCENE_PAGES,
  SCENE_THINKING
};

class SceneEngine {
public:
  SceneKind kind = SCENE_FACE;
  unsigned long untilMs = 0;
  bool dirty = false;
  String text = "";
  String style = "full";
  String source = "";
  String bitmapId = "";
  uint8_t bitmap[Config::BITMAP_1BPP_BYTES];
  uint8_t pages[Config::MAX_BITMAP_PAGES][Config::BITMAP_1BPP_BYTES];
  bool pageReady[Config::MAX_BITMAP_PAGES] = {false};
  uint8_t pageCount = 0;
  uint8_t currentPage = 0;
  unsigned long pageDurationMs = Config::MIN_BITMAP_PAGE_MS;
  unsigned long nextPageMs = 0;

  const char* sceneName() const {
    if (kind == SCENE_TEXT && millis() < untilMs) return "text";
    if (kind == SCENE_BITMAP && millis() < untilMs) return "bitmap";
    if (kind == SCENE_PAGES && millis() < untilMs) return "pages";
    if (kind == SCENE_THINKING && millis() < untilMs) return "thinking";
    return "face";
  }

  Mood sceneMood() const {
    if (kind == SCENE_THINKING) return MOOD_THINKING;
    if (kind == SCENE_TEXT) return MOOD_READING;
    if (kind == SCENE_BITMAP || kind == SCENE_PAGES) return source == "deepseek" ? MOOD_REPLYING : MOOD_READING;
    return MOOD_NORMAL;
  }

  bool active(unsigned long now) {
    expire(now);
    return kind != SCENE_FACE;
  }

  void cancel() {
    kind = SCENE_FACE;
    untilMs = 0;
    dirty = false;
    pageCount = 0;
    currentPage = 0;
  }

  void showText(const String& value, unsigned long durationMs, const String& styleName, const String& sourceName) {
    text = value.substring(0, 240);
    style = styleName.length() ? styleName : "full";
    source = sourceName;
    untilMs = millis() + clampDuration(durationMs);
    kind = SCENE_TEXT;
    dirty = true;
  }

  bool showBitmapBase64(const String& id, const char* data, unsigned long durationMs, const String& sourceName = "console") {
    if (!data || strlen(data) == 0) return false;
    size_t decodedLen = 0;
    int rc = mbedtls_base64_decode(
      bitmap,
      sizeof(bitmap),
      &decodedLen,
      reinterpret_cast<const unsigned char*>(data),
      strlen(data)
    );
    if (rc != 0 || decodedLen != sizeof(bitmap)) return false;

    bitmapId = id;
    source = sourceName;
    pageDurationMs = clampBitmapDuration(durationMs);
    untilMs = millis() + pageDurationMs;
    kind = SCENE_BITMAP;
    dirty = true;
    return true;
  }

  void showThinking(unsigned long durationMs, const String& sourceName) {
    source = sourceName;
    untilMs = millis() + clampDuration(durationMs);
    kind = SCENE_THINKING;
    dirty = true;
  }

  bool addBitmapPageBase64(const String& batchId, uint8_t pageIndex, uint8_t totalPages, const char* data, unsigned long durationMs, const String& sourceName) {
    if (!data || totalPages == 0 || totalPages > Config::MAX_BITMAP_PAGES || pageIndex >= totalPages) return false;
    size_t decodedLen = 0;
    int rc = mbedtls_base64_decode(
      pages[pageIndex],
      Config::BITMAP_1BPP_BYTES,
      &decodedLen,
      reinterpret_cast<const unsigned char*>(data),
      strlen(data)
    );
    if (rc != 0 || decodedLen != Config::BITMAP_1BPP_BYTES) return false;
    if (batchId != bitmapId || pageCount != totalPages) {
      bitmapId = batchId;
      pageCount = totalPages;
      currentPage = 0;
      for (uint8_t i = 0; i < Config::MAX_BITMAP_PAGES; i++) pageReady[i] = false;
    }
    pageReady[pageIndex] = true;
    source = sourceName;
    pageDurationMs = clampBitmapDuration(durationMs);
    if (allPagesReady()) {
      kind = SCENE_PAGES;
      untilMs = millis() + pageDurationMs * pageCount;
      nextPageMs = millis() + pageDurationMs;
      currentPage = 0;
      dirty = true;
    }
    return true;
  }

  bool shouldYieldToFace(Mood mood) const {
    return kind != SCENE_FACE &&
      (mood == MOOD_HOT || mood == MOOD_SLEEP || mood == MOOD_OFFLINE);
  }

  bool render(DisplayEngine& display, unsigned long now) {
    expire(now);
    if (kind == SCENE_FACE) return false;
    if (kind == SCENE_PAGES && now >= nextPageMs && currentPage + 1 < pageCount) {
      currentPage++;
      nextPageMs = now + pageDurationMs;
      dirty = true;
    }
    if (kind == SCENE_THINKING) dirty = true;
    if (!dirty) return true;

    display.setScreen(true);
    if (kind == SCENE_TEXT) {
      display.drawConsoleText(text, style);
    } else if (kind == SCENE_BITMAP) {
      display.drawBitmap1bpp(bitmap);
    } else if (kind == SCENE_PAGES) {
      display.drawBitmap1bpp(pages[currentPage]);
    } else if (kind == SCENE_THINKING) {
      drawThinkingScene(display, now);
    }
    dirty = false;
    return true;
  }

private:
  unsigned long clampDuration(unsigned long durationMs) const {
    if (durationMs == 0) return Config::SCENE_DEFAULT_MS;
    return constrain(durationMs, 500UL, 30000UL);
  }

  unsigned long clampBitmapDuration(unsigned long durationMs) const {
    if (durationMs < Config::MIN_BITMAP_PAGE_MS) return Config::MIN_BITMAP_PAGE_MS;
    return constrain(durationMs, Config::MIN_BITMAP_PAGE_MS, 30000UL);
  }

  bool allPagesReady() const {
    if (pageCount == 0) return false;
    for (uint8_t i = 0; i < pageCount; i++) if (!pageReady[i]) return false;
    return true;
  }

  void drawThinkingScene(DisplayEngine& display, unsigned long now) {
    if (!display.screenOn) return;
    display.oled.clearBuffer();
    display.oled.setFont(u8g2_font_6x12_tr);
    display.oled.drawStr(28, 18, "thinking");
    int dots = (now / 350) % 4;
    for (int i = 0; i < dots; i++) display.oled.drawDisc(47 + i * 10, 35, 2);
    display.oled.drawCircle(64, 48, 8);
    display.oled.sendBuffer();
  }

  void expire(unsigned long now) {
    if (kind != SCENE_FACE && (long)(now - untilMs) >= 0) cancel();
  }
};

// ========================= ScreenPolicy =========================
class ScreenPolicy {
public:
  bool screenOn = true;
  unsigned long inactiveSinceMs = 0;
  unsigned long manualOffUntilMs = 0;
  String offReason = "";

  void update(DisplayEngine& display, const FaceEngine& face, const SceneEngine& scene, const RuntimeConfig& cfg, const MacLink& mac, bool fanFailsafe) {
    unsigned long now = millis();
    bool forceOn = scene.kind != SCENE_FACE || face.mood == MOOD_HOT || fanFailsafe;
    bool sleepish = face.isSleepFamily();

    if (manualOffUntilMs && (long)(now - manualOffUntilMs) < 0 && !forceOn) {
      offReason = "manual_screen_off";
      set(display, false);
      return;
    }
    if (manualOffUntilMs && (long)(now - manualOffUntilMs) >= 0) {
      manualOffUntilMs = 0;
    }

    if (!sleepish || forceOn) {
      inactiveSinceMs = 0;
      offReason = "";
      set(display, true);
      return;
    }

    if (inactiveSinceMs == 0) inactiveSinceMs = now;
    if (now - inactiveSinceMs >= cfg.sleepScreenOffMs) {
      if (mac.locked) offReason = "locked_sleep_timeout";
      else if (!mac.macAvailable()) offReason = "offline_timeout";
      else offReason = "idle_sleep_timeout";
      set(display, false);
    } else {
      offReason = "";
      set(display, true);
    }
  }

  unsigned long inactiveAgeMs() const {
    return inactiveSinceMs ? millis() - inactiveSinceMs : 0;
  }

  void wake(DisplayEngine& display) {
    manualOffUntilMs = 0;
    inactiveSinceMs = 0;
    offReason = "";
    set(display, true);
  }

  void requestManualOff(DisplayEngine& display, unsigned long durationMs = 300000UL) {
    manualOffUntilMs = millis() + durationMs;
    inactiveSinceMs = millis();
    offReason = "manual_screen_off";
    set(display, false);
  }

private:
  void set(DisplayEngine& display, bool on) {
    screenOn = on;
    display.setScreen(on);
  }
};

extern DisplayEngine display;

// ========================= ConfigPortal =========================
class ConfigPortal {
public:
  WebServer server;
  bool active = false;
  bool serverStarted = false;
  bool otaActive = false;
  bool otaRejected = false;
  unsigned long otaLastMs = 0;
  unsigned long startedAt = 0;
  unsigned long timeoutMs = Config::CONFIG_PORTAL_TIMEOUT_MS;
  size_t otaTotal = 0;
  size_t otaExpected = 0;
  String reason = "";
  String otaToken = "";
  String lastOtaResult = "none";
  String lastOtaError = "";
  String onboardingState = "idle";
  String wifiConnectState = "idle";
  String mqttVerificationState = "not_started";
  String configApplyResult = "none";
  String lastWifiError = "";
  String fallbackReason = "";
  unsigned long restartAtMs = 0;
  unsigned long successStopAtMs = 0;
  unsigned long lastHttpRequestAtMs = 0;
  bool restartScheduled = false;

  ConfigPortal() : server(80) {}

  void beginServer(NetworkConfig& cfg) {
    prefs.begin("bkb-sec", false);
    otaToken = prefs.getString("ota", "");
    if (!serverStarted) {
      bindRoutes(cfg);
      const char* headerKeys[] = {"X-OTA-Token", "Content-Length"};
      server.collectHeaders(headerKeys, 2);
      server.begin();
      serverStarted = true;
    }
  }

  void begin(NetworkConfig& cfg, DisplayEngine& display, const String& why = "manual", unsigned long timeout = Config::CONFIG_PORTAL_TIMEOUT_MS) {
    if (active) {
      reason = why;
      if (timeout == 0 || timeoutMs != 0) timeoutMs = timeout;
      if (why == "app_command") startedAt = millis();
      return;
    }
    WiFi.mode(WIFI_AP_STA);
    beginServer(cfg);
    WiFi.softAP(Config::CONFIG_AP_SSID, Config::CONFIG_AP_PASS);
    active = true;
    reason = why;
    timeoutMs = timeout;
    startedAt = millis();
    display.setScreen(true);
    onboardingState = cfg.pending ? "validating_candidate" : "waiting_for_config";
    display.drawText("SETUP AP", Config::CONFIG_AP_SSID, "192.168.4.1", timeout == 0 ? "recovery" : "10 min");
    Serial.printf("Config portal active: reason=%s ssid=%s ip=%s\n", reason.c_str(), Config::CONFIG_AP_SSID, WiFi.softAPIP().toString().c_str());
  }

  void stop(DisplayEngine& display, bool force = false) {
    if (!active) return;
    if (!force && (restartScheduled || onboardingState == "validating_candidate" || onboardingState == "verifying_mqtt")) return;
    WiFi.softAPdisconnect(true);
    active = false;
    reason = "";
    startedAt = 0;
    timeoutMs = Config::CONFIG_PORTAL_TIMEOUT_MS;
    onboardingState = "idle";
    display.drawText("Config AP", "closed", "", "");
  }

  void saveOtaToken(const String& token) {
    otaToken = token;
    prefs.putString("ota", otaToken);
  }

  unsigned long ageMs() const {
    return active && startedAt ? millis() - startedAt : 0;
  }

  unsigned long remainingMs() const {
    if (!active || timeoutMs == 0) return 0;
    unsigned long age = ageMs();
    return age >= timeoutMs ? 0 : timeoutMs - age;
  }

  void touch() {
    lastHttpRequestAtMs = millis();
    if (active && timeoutMs > 0) startedAt = millis();
  }

  void scheduleNetworkApply(DisplayEngine& display, const String& source) {
    restartScheduled = true;
    restartAtMs = millis() + Config::CONFIG_RESTART_DELAY_MS;
    onboardingState = "config_saved";
    wifiConnectState = "restart_pending";
    mqttVerificationState = "not_started";
    configApplyResult = "accepted";
    fallbackReason = "";
    reason = source;
    timeoutMs = 0;
    startedAt = millis();
    display.setScreen(true);
    display.drawText("Wi-Fi saved", "Restarting", "Setup AP stays", "for recovery");
  }

  void markWiFiConnecting(const String& ssid) {
    onboardingState = "verifying_wifi";
    wifiConnectState = "connecting";
    lastWifiError = "";
    configApplyResult = "verifying";
    Serial.printf("Network onboarding: verifying Wi-Fi %s\n", ssid.c_str());
  }

  void markWiFiConnected(const String& ip) {
    onboardingState = "verifying_mqtt";
    wifiConnectState = "connected";
    mqttVerificationState = "connecting";
    configApplyResult = "verifying";
    Serial.printf("Network onboarding: Wi-Fi connected %s\n", ip.c_str());
  }

  void markWiFiFailure(const String& error) {
    onboardingState = "wifi_failed";
    wifiConnectState = "failed";
    lastWifiError = error;
    configApplyResult = "failed";
  }

  void markMqttFailure(const String& error) {
    onboardingState = "mqtt_failed";
    mqttVerificationState = "failed";
    configApplyResult = "failed";
    lastWifiError = error;
  }

  void markFallback(const String& why) {
    onboardingState = "fallback_active";
    wifiConnectState = "fallback_connecting";
    mqttVerificationState = "not_started";
    configApplyResult = "failed";
    fallbackReason = why;
    reason = "config_failed";
    timeoutMs = 0;
    startedAt = millis();
  }

  void markComplete(NetworkConfig& cfg) {
    onboardingState = "completed";
    wifiConnectState = "connected";
    mqttVerificationState = "connected";
    configApplyResult = "success";
    lastWifiError = "";
    fallbackReason = "";
    successStopAtMs = millis() + Config::PORTAL_SUCCESS_GRACE_MS;
    cfg.lastSuccessfulTransition = cfg.wifiSsid + " -> " + WiFi.localIP().toString();
  }

  void loop(DisplayEngine& display) {
    if (serverStarted) server.handleClient();
    if (restartScheduled && (long)(millis() - restartAtMs) >= 0) {
      restartScheduled = false;
      ESP.restart();
    }
    if (active && successStopAtMs > 0 && (long)(millis() - successStopAtMs) >= 0) {
      successStopAtMs = 0;
      stop(display, false);
    }
    if (active && timeoutMs > 0 && ageMs() > timeoutMs && !otaActive) {
      stop(display, false);
    }
  }

private:
  Preferences prefs;

  String otaStatusJson() {
    StaticJsonDocument<640> doc;
    size_t sketchSize = ESP.getSketchSize();
    size_t freeSpace = ESP.getFreeSketchSpace();
    bool supported = freeSpace > 0;
    bool tokenRequired = otaToken.length() > 0;
    doc["ok"] = true;
    doc["fw"] = "MacESP32Console";
    doc["fw_version"] = Config::FW_VERSION;
    doc["free_heap"] = ESP.getFreeHeap();
    doc["sketch_size"] = sketchSize;
    doc["free_sketch_space"] = freeSpace;
    doc["ota_supported"] = supported;
    doc["token_required"] = tokenRequired;
    doc["security_level"] = tokenRequired ? "token_required" : "open_lan_alpha";
    doc["last_ota_result"] = lastOtaResult;
    doc["last_ota_error"] = lastOtaError;
    doc["reason"] = supported ? "ok" : "no_ota_partition_or_no_free_sketch_space";
    char out[640];
    size_t n = serializeJson(doc, out);
    return String(out).substring(0, n);
  }

  bool tokenAllowed() {
    if (otaToken.length() == 0) return true;
    return server.header("X-OTA-Token") == otaToken;
  }

  void failOta(const String& message) {
    lastOtaResult = "failed";
    lastOtaError = message;
    otaRejected = true;
    Update.abort();
    display.setScreen(true);
    display.drawText(message == "token_failed" ? "TOKEN FAIL" : "OTA FAIL", message, "current fw kept", "");
  }

  String htmlEscape(String value) {
    value.replace("&", "&amp;");
    value.replace("<", "&lt;");
    value.replace(">", "&gt;");
    value.replace("\"", "&quot;");
    value.replace("'", "&#39;");
    return value;
  }

  const char* wifiStatusName() const {
    switch (WiFi.status()) {
      case WL_CONNECTED: return "connected";
      case WL_NO_SSID_AVAIL: return "ssid_not_found";
      case WL_CONNECT_FAILED: return "authentication_failed";
      case WL_CONNECTION_LOST: return "connection_lost";
      case WL_DISCONNECTED: return "disconnected";
      case WL_IDLE_STATUS: return "idle";
      default: return "unknown";
    }
  }

  String portalStatusJson(NetworkConfig& cfg) {
    StaticJsonDocument<1536> doc;
    StaticJsonDocument<512> v2;
    deserializeJson(v2, networkV2StatusJson());
    doc["ok"] = true;
    doc["fw_version"] = Config::FW_VERSION;
    doc["onboarding_state"] = v2["phase"] | onboardingState;
    doc["portal_active"] = active;
    doc["portal_reason"] = reason;
    doc["portal_age_ms"] = ageMs();
    doc["portal_timeout_ms"] = timeoutMs;
    doc["portal_remaining_ms"] = remainingMs();
    doc["setup_ap"] = Config::CONFIG_AP_SSID;
    doc["setup_ap_ip"] = WiFi.softAPIP().toString();
    doc["setup_ap_clients"] = WiFi.softAPgetStationNum();
    doc["setup_ap_http_reachable"] = true;
    doc["current_ssid"] = WiFi.status() == WL_CONNECTED ? WiFi.SSID() : cfg.wifiSsid;
    doc["candidate_ssid"] = networkV2CandidateSsid();
    doc["candidate_pending"] = networkV2CandidatePending();
    doc["profile_count"] = v2["profile_count"] | 0;
    doc["wifi_connect_state"] = wifiConnectState;
    doc["wifi_status"] = wifiStatusName();
    doc["wifi_connected"] = WiFi.status() == WL_CONNECTED;
    doc["wifi_ip"] = WiFi.status() == WL_CONNECTED ? WiFi.localIP().toString() : "";
    doc["last_wifi_error"] = lastWifiError.length() ? lastWifiError : cfg.lastApplyError;
    doc["mqtt_host"] = cfg.mqttHost;
    doc["mqtt_port"] = cfg.mqttPort;
    doc["broker_discovery_method"] = v2["broker_method"] | "none";
    doc["broker_instance"] = v2["broker_instance"] | "";
    doc["broker_address"] = v2["broker_address"] | "";
    doc["mqtt_verification_state"] = mqttVerificationState;
    doc["config_apply_result"] = cfg.lastApplyResult == "pending" ? configApplyResult : cfg.lastApplyResult;
    doc["fallback_reason"] = fallbackReason;
    doc["last_successful_network_transition"] = cfg.lastSuccessfulTransition;
    String out;
    serializeJson(doc, out);
    return out;
  }

  void bindRoutes(NetworkConfig& cfg) {
    server.on("/", HTTP_GET, [&cfg, this]() {
      touch();
      String html = "<!doctype html><html lang='zh'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'>"
                    "<style>body{font-family:-apple-system,BlinkMacSystemFont,sans-serif;margin:0;padding:24px;background:#101114;color:#f5f5f7}"
                    ".card{max-width:460px;margin:auto;background:#1c1d21;padding:22px;border-radius:16px}h2{margin-top:0}label{display:block;margin-top:12px;color:#c7c7cc}"
                    "input,select,button{font:inherit;width:100%;box-sizing:border-box;margin:6px 0;padding:12px;border-radius:10px;border:1px solid #3a3a3c;background:#2c2c2e;color:#fff}"
                    "button{background:#0a84ff;border:0;font-weight:600}.secondary{background:#3a3a3c}.row{display:flex;gap:8px}.row>*{flex:1}"
                    "#status{white-space:pre-wrap;background:#111;padding:12px;border-radius:10px;color:#8ee39b;font-size:13px}.hint{color:#aaa;font-size:13px}</style></head>"
                    "<body><div class='card'><h2>Mac-ESP32 换网</h2><p class='hint'>选择新 Wi-Fi。密码不会从设备读取或显示。</p>"
                    "<label>Wi-Fi</label><select id='ssid'><option value='" + htmlEscape(cfg.wifiSsid) + "'>" + htmlEscape(cfg.wifiSsid) + "（当前/候选）</option></select>"
                    "<div class='row'><button class='secondary' onclick='scanWifi()'>扫描附近 Wi-Fi</button><button class='secondary' onclick='refreshStatus()'>刷新状态</button></div>"
                    "<label>Wi-Fi 密码</label><input id='pass' placeholder='输入新密码' type='password' autocomplete='new-password'>"
                    "<label><input id='open' type='checkbox' style='width:auto'> 这是无密码网络</label>"
                    "<details><summary>高级 Broker 回退</summary><label>Mac MQTT 地址（可留空，优先 Bonjour）</label><input id='mqtt' value=''>"
                    "<label>MQTT 端口</label><input id='port' value='" + String(cfg.mqttPort) + "' inputmode='numeric'></details>"
                    "<button onclick='submitConfig()'>更换 Wi-Fi</button><p id='status'>正在读取设备状态...</p>"
                    "<script>async function refreshStatus(){try{let r=await fetch('/status',{cache:'no-store'});let j=await r.json();document.getElementById('status').textContent='状态：'+j.onboarding_state+'\\nWi-Fi：'+j.wifi_connect_state+'\\nMQTT：'+j.mqtt_verification_state+'\\n结果：'+j.config_apply_result+(j.last_wifi_error?'\\n错误：'+j.last_wifi_error:'');}catch(e){document.getElementById('status').textContent='设备正在切换网络，请稍候...';}}"
                    "async function scanWifi(){document.getElementById('status').textContent='正在扫描...';for(let i=0;i<12;i++){let r=await fetch('/scan',{cache:'no-store'});let j=await r.json();if(!j.scanning&&j.networks){let s=document.getElementById('ssid');s.innerHTML='';j.networks.forEach(n=>{let o=document.createElement('option');o.value=n.ssid;o.textContent=n.ssid+'  '+n.rssi+' dBm';s.appendChild(o)});break;}await new Promise(x=>setTimeout(x,500));}refreshStatus();}"
                    "async function submitConfig(){let open=document.getElementById('open').checked;let body={ssid:document.getElementById('ssid').value,password:open?'':document.getElementById('pass').value,open_network:open,mqtt_host:document.getElementById('mqtt').value,mqtt_port:Number(document.getElementById('port').value)};if(!open&&!body.password){document.getElementById('status').textContent='请输入密码，或勾选无密码网络。';return;}document.getElementById('status').textContent='正在保存并验证...';let r=await fetch('/config',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify(body)});document.getElementById('status').textContent=await r.text();}"
                    "setInterval(refreshStatus,2000);refreshStatus();</script></div></body></html>";
      server.send(200, "text/html", html);
    });
    server.on("/status", HTTP_GET, [&cfg, this]() {
      touch();
      server.sendHeader("Access-Control-Allow-Origin", "*");
      server.send(200, "application/json", portalStatusJson(cfg));
    });
    server.on("/scan", HTTP_GET, [this]() {
      touch();
      server.sendHeader("Access-Control-Allow-Origin", "*");
      String out = networkV2ScanJson(true);
      server.send(networkV2ScanInProgress() ? 202 : 200, "application/json", out);
    });
    server.on("/ota/status", HTTP_GET, [this]() {
      server.sendHeader("Access-Control-Allow-Origin", "*");
      server.send(200, "application/json", otaStatusJson());
    });
    server.on("/ota/upload", HTTP_OPTIONS, [this]() {
      server.sendHeader("Access-Control-Allow-Origin", "*");
      server.sendHeader("Access-Control-Allow-Headers", "content-type,x-firmware-name,x-ota-token");
      server.send(204);
    });
    server.on("/ota/upload", HTTP_POST, [this]() {
      server.sendHeader("Access-Control-Allow-Origin", "*");
      if (otaRejected) {
        int code = lastOtaError == "token_failed" ? 403 : 400;
        server.send(code, "application/json", "{\"ok\":false,\"error\":\"" + lastOtaError + "\"}");
      } else if (Update.hasError()) {
        lastOtaResult = "failed";
        lastOtaError = "update_failed";
        display.setScreen(true);
        display.drawText("OTA FAIL", String(Update.getError()), "current fw kept", "");
        server.send(500, "application/json", "{\"ok\":false,\"error\":\"update_failed\"}");
      } else {
        lastOtaResult = "success";
        lastOtaError = "";
        display.setScreen(true);
        display.drawText("OTA", "REBOOTING", "", "");
        server.send(200, "application/json", "{\"ok\":true,\"rebooting\":true}");
        delay(600);
        ESP.restart();
      }
      otaActive = false;
    }, [this]() {
      HTTPUpload& upload = server.upload();
      if (upload.status == UPLOAD_FILE_START) {
        otaActive = true;
        otaRejected = false;
        otaTotal = 0;
        otaExpected = (size_t)server.header("Content-Length").toInt();
        otaLastMs = millis();
        display.setScreen(true);
        display.drawText("OTA READY", "CHECKING", upload.filename, "");
        if (!tokenAllowed()) {
          failOta("token_failed");
          return;
        }
        size_t freeSpace = ESP.getFreeSketchSpace();
        if (freeSpace == 0 || !Update.begin(freeSpace)) {
          failOta("no_ota_space");
          return;
        }
        lastOtaResult = "uploading";
        lastOtaError = "";
      } else if (upload.status == UPLOAD_FILE_WRITE) {
        if (!otaRejected && !Update.hasError()) {
          size_t written = Update.write(upload.buf, upload.currentSize);
          if (written != upload.currentSize) {
            failOta("write_incomplete");
            return;
          }
          otaTotal += written;
          if (millis() - otaLastMs > 350) {
            otaLastMs = millis();
            int pct = otaExpected > 0 ? min(99, (int)((otaTotal * 100UL) / otaExpected)) : 0;
            String line = otaExpected > 0 ? String(pct) + "%" : String(otaTotal) + "B";
            display.drawText("OTA UPDATE", "WRITING", line, "");
          }
        }
      } else if (upload.status == UPLOAD_FILE_END) {
        if (otaRejected) return;
        display.drawText("OTA UPDATE", "VERIFYING", String(otaTotal) + " bytes", "");
        if (!Update.end(true)) {
          failOta("verify_failed");
        }
      } else if (upload.status == UPLOAD_FILE_ABORTED) {
        otaActive = false;
        failOta("aborted");
      }
    });
    server.on("/config", HTTP_OPTIONS, [this]() {
      touch();
      server.sendHeader("Access-Control-Allow-Origin", "*");
      server.sendHeader("Access-Control-Allow-Headers", "content-type");
      server.send(204);
    });
    server.on("/config", HTTP_POST, [&cfg, this]() {
      touch();
      String ssid;
      String pass;
      String mqtt;
      int port = Config::MQTT_PORT;
      bool passwordProvided = false;
      bool openNetwork = false;
      String body = server.arg("plain");
      body.trim();
      if (body.startsWith("{")) {
        StaticJsonDocument<512> doc;
        DeserializationError err = deserializeJson(doc, body);
        if (err) {
          server.sendHeader("Access-Control-Allow-Origin", "*");
          server.send(400, "application/json", "{\"ok\":false,\"error\":\"bad_json\"}");
          return;
        }
        ssid = doc["ssid"] | "";
        passwordProvided = doc.containsKey("password") || doc.containsKey("pass");
        pass = doc["password"] | doc["pass"] | "";
        openNetwork = doc["open_network"] | false;
        mqtt = doc["mqtt_host"] | doc["mqtt"] | "";
        port = doc["mqtt_port"] | doc["port"] | Config::MQTT_PORT;
      } else {
        ssid = server.arg("ssid");
        passwordProvided = server.hasArg("pass") || server.hasArg("password");
        pass = server.arg("pass");
        if (pass.length() == 0) pass = server.arg("password");
        openNetwork = server.hasArg("open_network") && server.arg("open_network") != "false";
        mqtt = server.arg("mqtt");
        if (mqtt.length() == 0) mqtt = server.arg("mqtt_host");
        String portArg = server.arg("port");
        if (portArg.length() == 0) portArg = server.arg("mqtt_port");
        port = portArg.toInt();
      }
      ssid.trim();
      mqtt.trim();
      if (ssid.length() == 0) {
        server.sendHeader("Access-Control-Allow-Origin", "*");
        server.send(400, "application/json", "{\"ok\":false,\"error\":\"missing_ssid\"}");
        return;
      }
      if (!openNetwork && (!passwordProvided || pass.length() == 0)) {
        server.sendHeader("Access-Control-Allow-Origin", "*");
        server.send(400, "application/json", "{\"ok\":false,\"error\":\"password_required_or_mark_open_network\"}");
        return;
      }
      if (!networkV2StageCandidate(ssid, openNetwork ? String("") : pass, openNetwork, 50, "setup_ap")) {
        server.sendHeader("Access-Control-Allow-Origin", "*");
        server.send(400, "application/json", "{\"ok\":false,\"error\":\"invalid_network_config\"}");
        return;
      }
      if (mqtt.length()) cfg.rememberBroker(mqtt, port);
      server.sendHeader("Access-Control-Allow-Origin", "*");
      server.send(202, "application/json", "{\"ok\":true,\"accepted\":true,\"onboarding_state\":\"candidate_verifying\",\"restarting\":false}");
    });
  }
};

// ========================= Globals =========================
DisplayEngine display;
RuntimeConfig runtimeConfig;
NetworkConfig networkConfig;
MacLink macLink;
FaceEngine faceEngine;
FanController fanController;
SceneEngine sceneEngine;
ScreenPolicy screenPolicy;
ConfigPortal configPortal;
WiFiProfileStore wifiProfiles;
BrokerDiscovery brokerDiscovery;
BLEProvisioningTransport bleProvisioning;
WiFiClient wifiClient;
PubSubClient mqttClient(wifiClient);

const char* networkReason();
String macLinkStatus();
void publishPetState(bool retain);

class ExpressionEngine {
public:
  String mode = "normal";
  String mood = "";
  String accessory = "none";
  String motion = "";
  String reason = "";
  String source = "none";
  int energy = -1;
  int attention = -1;
  int stress = -1;
  int priority = 0;
  unsigned long updatedAtMs = 0;
  unsigned long ttlMs = 0;
  unsigned long expiresAtMs = 0;
  unsigned long lastAppliedMs = 0;
  unsigned long transitionUntilMs = 0;
  String lastAppliedSignature = "";
  String transition = "none";
  String lastClearReason = "";
  bool active = false;
  bool expired = false;

  unsigned long defaultTtlFor(const String& nextMode, const String& nextAccessory, const String& nextSource) const {
    if (nextSource == "manual_test") return 60000UL;
    if (nextAccessory == "music") return 120000UL;
    if (nextAccessory == "code" || nextMode == "coding" || nextMode == "focus") return 180000UL;
    if (nextAccessory == "moon" || nextMode == "night") return 20UL * 60UL * 1000UL;
    if (nextAccessory == "ota" || nextMode == "ota") return 120000UL;
    if (nextAccessory == "wifi" || nextAccessory == "network" || nextAccessory == "heat") return 120000UL;
    return 120000UL;
  }

  String signatureFor(JsonDocument& doc) const {
    String nextMode = String(doc["mode"] | "normal");
    String nextMood = String(doc["mood"] | nextMode.c_str());
    String nextAccessory = String(doc["accessory"] | "none");
    String nextMotion = String(doc["motion"] | "");
    String nextReason = String(doc["reason"] | "");
    String nextSource = String(doc["source"] | "companion");
    int nextPriority = doc["priority"] | 0;
    return nextMode + "|" + nextMood + "|" + nextAccessory + "|" + nextMotion + "|" + nextReason + "|" + nextSource + "|" + String(nextPriority);
  }

  bool isCriticalAccessory() const {
    return accessory == "wifi" || accessory == "network" || accessory == "heat" || accessory == "ota";
  }

  bool shouldClearForNetwork() const {
    return active && !isCriticalAccessory();
  }

  bool ownsFaceLayer(unsigned long now, const String& sceneName) const {
    if (sceneName != "face" || !active) return false;
    if (ttlMs > 0 && (long)(now - expiresAtMs) >= 0) return false;
    if (String(networkReason()) != "ok" && !isCriticalAccessory()) return false;
    return true;
  }

  bool apply(JsonDocument& doc) {
    unsigned long now = millis();
    String signature = signatureFor(doc);
    if (signature == lastAppliedSignature && now - lastAppliedMs < 2000UL) {
      return false;
    }
    String previous = (active ? mood : String("none")) + "/" + (active ? accessory : String("none"));
    mode = String(doc["mode"] | "normal");
    mood = String(doc["mood"] | mode.c_str());
    energy = doc["energy"] | energy;
    attention = doc["attention"] | attention;
    stress = doc["stress"] | stress;
    accessory = String(doc["accessory"] | "none");
    motion = String(doc["motion"] | "");
    reason = String(doc["reason"] | "");
    source = String(doc["source"] | "companion");
    priority = constrain((int)(doc["priority"] | priority), 0, 100);
    unsigned long requestedTtl = (unsigned long)(doc["ttl_ms"] | 0);
    ttlMs = requestedTtl > 0 ? constrain(requestedTtl, 5000UL, 30UL * 60UL * 1000UL) : defaultTtlFor(mode, accessory, source);
    updatedAtMs = now;
    expiresAtMs = updatedAtMs + ttlMs;
    lastAppliedMs = now;
    lastAppliedSignature = signature;
    transition = previous + " -> " + mood + "/" + accessory;
    transitionUntilMs = now + 650UL;
    active = true;
    expired = false;
    return true;
  }

  void clear(const String& why = "cleared") {
    mode = "normal";
    mood = "";
    accessory = "none";
    motion = "";
    reason = why;
    source = "none";
    energy = -1;
    attention = -1;
    stress = -1;
    priority = 0;
    ttlMs = 0;
    expiresAtMs = 0;
    updatedAtMs = millis();
    transition = "cleared";
    transitionUntilMs = 0;
    lastClearReason = why;
    active = false;
    expired = (why == "expired");
  }

  void update(unsigned long now) {
    if (active && ttlMs > 0 && (long)(now - expiresAtMs) >= 0) {
      clear("expired");
    }
  }

  unsigned long ageMs(unsigned long now) const {
    if (updatedAtMs == 0) return 0;
    return now - updatedAtMs;
  }

  unsigned long remainingMs(unsigned long now) const {
    if (!active || ttlMs == 0) return 0;
    if ((long)(now - expiresAtMs) >= 0) return 0;
    return expiresAtMs - now;
  }

  template <typename TDoc>
  void addJson(TDoc& doc, const char* fallbackMood) {
    unsigned long now = millis();
    doc["companion_mode"] = active ? mode : "normal";
    doc["expression_mood"] = active && mood.length() ? mood : fallbackMood;
    doc["expression_energy"] = active ? energy : -1;
    doc["expression_attention"] = active ? attention : -1;
    doc["expression_stress"] = active ? stress : -1;
    doc["expression_accessory"] = active ? accessory : "none";
    doc["expression_motion"] = active ? motion : "none";
    doc["expression_reason"] = reason;
    doc["expression_source"] = active ? source : "none";
    doc["expression_age_ms"] = ageMs(now);
    doc["expression_ttl_ms"] = active ? ttlMs : 0;
    doc["expression_ttl_remaining_ms"] = remainingMs(now);
    doc["expression_expired"] = expired;
    doc["expression_priority"] = active ? priority : 0;
    doc["expression_transition"] = transition;
    doc["expression_last_clear_reason"] = lastClearReason;
    doc["expression_personality"] = active ? personalityLabel() : "base_face";
  }

  void drawExpressionFace(DisplayEngine& display, Mood baseMood, unsigned long now, const String& sceneName) {
    if (!display.screenOn || !ownsFaceLayer(now, sceneName)) return;
    display.beginFaceFrame();
    U8G2& o = display.oled;
    o.setDrawColor(1);
    drawExpressionEyes(o, baseMood, now);
    drawExpressionMouth(o, baseMood, now);
    drawExpressionAccessory(o, now);
    drawExpressionMotion(o, now);
    drawTransition(o, now);
    display.endFaceFrame();
  }

private:
  bool isMood(const char* value) const {
    return mood == value || mode == value;
  }

  int bob(unsigned long now, int amplitude = 2, unsigned long rate = 260) const {
    if (motion == "bounce") {
      int phase = (now / 360) % 4;
      if (phase == 1) return -1;
      if (phase == 3) return 1;
      return 0;
    }
    if (motion == "breathe") return ((now / 900) % 2) ? 1 : 0;
    return 0;
  }

  void drawExpressionEyes(U8G2& o, Mood baseMood, unsigned long now) {
    int y = 28 + bob(now);
    if (motion == "slow_blink" && ((now / 1800) % 5) == 0) {
      o.drawHLine(33, y, 22);
      o.drawHLine(73, y, 22);
      return;
    }
    if (accessory == "code" || isMood("focus")) {
      int gaze = ((now / 1800) % 3) - 1;
      o.drawFrame(30, y - 8, 28, 13);
      o.drawFrame(70, y - 8, 28, 13);
      o.drawBox(42 + gaze, y - 3, 5, 5);
      o.drawBox(82 + gaze, y - 3, 5, 5);
      o.drawHLine(33, y - 11, 22);
      o.drawHLine(73, y - 11, 22);
    } else if (accessory == "music" || isMood("happy")) {
      o.drawRFrame(31, y - 10, 27, 18, 6);
      o.drawRFrame(70, y - 10, 27, 18, 6);
      o.drawDisc(43, y - 1, 3);
      o.drawDisc(82, y - 1, 3);
    } else if (accessory == "moon" || isMood("sleepy") || isMood("sleep")) {
      o.drawHLine(32, y, 24);
      o.drawHLine(72, y, 24);
      o.drawLine(32, y, 36, y + 2);
      o.drawLine(92, y, 96, y + 2);
    } else if (accessory == "wifi" || isMood("confused")) {
      o.drawCircle(43, y - 1, 7);
      o.drawFrame(73, y - 8, 20, 14);
      o.drawStr(101, 18, "?");
    } else if (accessory == "heat" || isMood("hot") || baseMood == MOOD_HOT) {
      o.drawLine(31, y - 5, 55, y - 9);
      o.drawLine(72, y - 9, 96, y - 5);
      o.drawBox(39, y - 1, 7, 4);
      o.drawBox(82, y - 1, 7, 4);
    } else if (accessory == "ota" || isMood("thinking")) {
      o.drawCircle(43, y - 2, 7);
      o.drawCircle(83, y - 2, 7);
      o.drawDisc(43, y - 2, 2);
      o.drawDisc(83, y - 2, 2);
      o.drawStr(99, 16, "...");
    } else {
      int drift = ((now / 2200) % 5 == 0) ? -1 : (((now / 2200) % 5 == 3) ? 1 : 0);
      o.drawRFrame(31, y - 9, 27, 16, 5);
      o.drawRFrame(70, y - 9, 27, 16, 5);
      o.drawDisc(43 + drift, y - 1, 2);
      o.drawDisc(82 + drift, y - 1, 2);
    }
  }

  void drawExpressionMouth(U8G2& o, Mood baseMood, unsigned long now) {
    int y = 48 + bob(now, 1, 420);
    if (accessory == "music" || isMood("happy")) {
      o.drawLine(51, y, 57, y + 3);
      o.drawLine(57, y + 3, 71, y + 3);
      o.drawLine(71, y + 3, 77, y);
    } else if (accessory == "heat" || isMood("hot") || baseMood == MOOD_HOT) {
      o.drawRFrame(58, y - 4, 13, 9, 3);
    } else if (accessory == "wifi" || isMood("confused")) {
      o.drawHLine(56, y, 14);
      o.drawPixel(74, y + ((now / 300) % 2));
    } else if (accessory == "ota" || isMood("thinking")) {
      o.drawDisc(56, y, 1);
      o.drawDisc(64, y, 1);
      o.drawDisc(72, y, 1);
    } else if (accessory == "moon" || isMood("sleepy") || isMood("sleep")) {
      o.drawHLine(57, y, 14);
    } else {
      o.drawHLine(53, y, 22);
    }
  }

  void drawExpressionAccessory(U8G2& o, unsigned long now) {
    o.setFont(u8g2_font_5x8_tr);
    if (accessory == "music") {
      int b = (motion == "bounce") ? (((now / 360) % 4 == 1) ? -1 : (((now / 360) % 4 == 3) ? 1 : 0)) : 0;
      o.drawLine(10, 5 - b, 10, 15 - b);
      o.drawLine(10, 5 - b, 18, 7 - b);
      o.drawDisc(8, 16 - b, 2);
      o.drawLine(116, 9 + b, 116, 20 + b);
      o.drawLine(116, 9 + b, 123, 11 + b);
      o.drawDisc(114, 21 + b, 2);
    } else if (accessory == "code") {
      int blink = (now / 450) % 2;
      o.drawStr(4, 61, blink ? ">_" : ">");
      o.drawStr(100, 61, "{}");
      if (blink) o.drawVLine(24, 54, 7);
    } else if (accessory == "wifi" || accessory == "network") {
      o.drawCircle(115, 12, 3);
      o.drawCircle(115, 12, 6);
      o.drawLine(109, 18, 121, 6);
      if (reason.indexOf("mqtt") >= 0 || reason.indexOf("MQTT") >= 0) o.drawStr(4, 9, "MQTT");
      else if (reason.indexOf("Mac") >= 0 || reason.indexOf("mac") >= 0) o.drawStr(4, 9, "MAC");
      else o.drawStr(4, 9, "WIFI");
    } else if (accessory == "moon") {
      o.drawDisc(112, 12, 7);
      o.setDrawColor(0);
      o.drawDisc(116, 9, 7);
      o.setDrawColor(1);
      o.drawStr(5, 9, "night");
    } else if (accessory == "calendar") {
      o.drawFrame(108, 5, 15, 14);
      o.drawHLine(108, 9, 15);
      o.drawStr(4, 9, "next");
    } else if (accessory == "heat") {
      int wave = (now / 420) % 3;
      o.drawLine(8, 10 + wave, 11, 5);
      o.drawLine(11, 5, 14, 10 + wave);
      o.drawLine(118, 11 - wave, 121, 5);
      o.drawLine(121, 5, 124, 11 - wave);
      o.drawDisc(99, 33 + wave, 2);
      o.drawLine(99, 29 + wave, 96, 24 + wave);
    } else if (accessory == "ota") {
      int w = (now / 180) % 22;
      o.drawFrame(102, 4, 22, 6);
      o.drawBox(103, 5, w, 4);
    }
  }

  void drawExpressionMotion(U8G2& o, unsigned long now) {
    if (motion == "alert") {
      if ((now / 850) % 2) {
        o.drawHLine(0, 0, 18);
        o.drawVLine(0, 0, 12);
        o.drawHLine(110, 0, 18);
        o.drawVLine(127, 0, 12);
        o.drawHLine(0, 63, 18);
        o.drawVLine(0, 52, 12);
        o.drawHLine(110, 63, 18);
        o.drawVLine(127, 52, 12);
      }
    } else if (motion == "progress") {
      int w = (now / 120) % 128;
      o.drawHLine(0, 63, w);
    } else if (motion == "breathe") {
      int w = 18 + ((now / 900) % 2) * 4;
      o.drawHLine(55, 59, w);
      o.drawPixel(50 + ((now / 1800) % 4), 59);
    } else if (motion == "bounce") {
      o.drawHLine(45, 60 + ((now / 360) % 2), 38);
    } else if (motion == "slow_blink") {
      o.drawHLine(53, 60, 22);
    }
  }

  void drawTransition(U8G2& o, unsigned long now) {
    if (transitionUntilMs == 0 || (long)(now - transitionUntilMs) >= 0) return;
    if ((now / 120) % 2) {
      o.drawHLine(26, 24, 76);
      o.drawHLine(30, 40, 68);
    }
  }

  const char* personalityLabel() const {
    if (accessory == "code") return "coding_focus";
    if (accessory == "music") return "music_calm";
    if (accessory == "moon") return "night_sleepy";
    if (accessory == "wifi" || accessory == "network") return "network_alert";
    if (accessory == "heat") return "thermal_watch";
    if (accessory == "ota") return "ota_thinking";
    if (accessory == "calendar") return "calendar_quiet";
    return "idle_calm";
  }
};

unsigned long lastMqttAttemptMs = 0;
unsigned long brokerWaitStartedMs = 0;
uint8_t mqttFailCount = 0;
uint8_t mqttRediscoveryCount = 0;
enum WiFiConnectPhase { WIFI_PHASE_IDLE, WIFI_PHASE_CONNECTING, WIFI_PHASE_CONNECTED };
WiFiConnectPhase wifiConnectPhase = WIFI_PHASE_IDLE;
enum NetworkScanPurpose { NETWORK_SCAN_NONE, NETWORK_SCAN_PROFILE_SELECTION, NETWORK_SCAN_PROVISIONING };
NetworkScanPurpose networkScanPurpose = NETWORK_SCAN_NONE;
String scannedSsid[16];
int scannedRssi[16];
bool scannedSecure[16];
int scannedCount = 0;
int profileAttemptOrder[WiFiProfileStore::MAX_PROFILES];
int profileAttemptCount = 0;
int profileAttemptPosition = 0;
int currentProfileIndex = -1;
bool attemptingCandidateProfile = false;
String networkV2Phase = "boot";
String networkV2Error = "";
String networkV2LastTransition = "boot";
String bleDataKind = "profiles";
unsigned long wifiAttemptStartedMs = 0;
unsigned long nextWifiAttemptMs = 0;
uint8_t wifiAttemptCount = 0;
String lastWifiAttemptError = "";
unsigned long lastPetStateMs = 0;
unsigned long lastTelemetryMs = 0;
unsigned long lastLegacyOnlineMs = 0;
unsigned long lastFaceFrameMs = 0;
unsigned long lastNetworkHintMs = 0;
String companionModeHint = "normal";
ExpressionEngine expressionEngine;
String displaySourceHint = "face";
String lastCommandSource = "";
unsigned long lastManualActionMs = 0;
String lastNetworkReasonValue = "";
String lastMacLinkValue = "";

void selectCandidateForConnection();
void requestProfileScan(NetworkScanPurpose purpose);

bool networkV2CandidatePending() { return wifiProfiles.candidatePending; }
String networkV2CandidateSsid() { return wifiProfiles.candidatePending ? wifiProfiles.candidate.ssid : String(""); }

bool networkV2StageCandidate(const String& ssid, const String& password, bool open, int priority,
                             const String& source, const String& profileId) {
  if (!wifiProfiles.stageCandidate(ssid, password, open, priority, source, profileId)) return false;
  selectCandidateForConnection();
  return true;
}

String networkV2ScanJson(bool requestScan) {
  if (requestScan && scannedCount == 0 && networkScanPurpose == NETWORK_SCAN_NONE) requestProfileScan(NETWORK_SCAN_PROVISIONING);
  DynamicJsonDocument doc(1024);
  doc["ok"] = true;
  doc["scanning"] = networkScanPurpose != NETWORK_SCAN_NONE;
  JsonArray networks = doc.createNestedArray("networks");
  int limit = min(scannedCount, 8);
  for (int i = 0; i < limit; i++) {
    JsonObject item = networks.createNestedObject();
    item["ssid"] = scannedSsid[i];
    item["rssi"] = scannedRssi[i];
    item["secure"] = scannedSecure[i];
  }
  String out;
  serializeJson(doc, out);
  return out;
}

String networkV2CompactScanJson() {
  // BLE GATT values are capped at 512 bytes. Keep the browser endpoint verbose
  // and use short keys for the encrypted BLE data characteristic.
  DynamicJsonDocument doc(512);
  doc["v"] = 2;
  doc["g"] = networkScanPurpose != NETWORK_SCAN_NONE;
  JsonArray networks = doc.createNestedArray("n");
  int limit = min(scannedCount, 6);
  for (int i = 0; i < limit; i++) {
    JsonObject item = networks.createNestedObject();
    item["s"] = scannedSsid[i];
    item["r"] = scannedRssi[i];
    item["q"] = scannedSecure[i];
  }
  String out;
  serializeJson(doc, out);
  return out;
}

bool networkV2ScanInProgress() { return networkScanPurpose != NETWORK_SCAN_NONE; }

String networkV2StatusJson() {
  StaticJsonDocument<512> doc;
  doc["v"] = 2;
  doc["id"] = Config::DEVICE_ID;
  doc["fw"] = Config::FW_VERSION;
  doc["phase"] = networkV2Phase;
  doc["transport"] = "ble";
  doc["session_id"] = bleProvisioning.sessionId;
  doc["ble_connected"] = bleProvisioning.clientConnected;
  doc["ble_authenticated"] = bleProvisioning.authenticated;
  doc["profile_count"] = wifiProfiles.count();
  doc["data_kind"] = bleDataKind;
  doc["scan_in_progress"] = networkV2ScanInProgress();
  doc["candidate_pending"] = wifiProfiles.candidatePending;
  doc["current_ssid"] = WiFi.status() == WL_CONNECTED ? WiFi.SSID() : "";
  doc["wifi_connected"] = WiFi.status() == WL_CONNECTED;
  doc["wifi_ip"] = WiFi.status() == WL_CONNECTED ? WiFi.localIP().toString() : "";
  doc["broker_method"] = brokerDiscovery.method;
  doc["broker_instance"] = brokerDiscovery.instance;
  doc["broker_address"] = brokerDiscovery.address;
  doc["broker_port"] = brokerDiscovery.port;
  doc["mqtt_connected"] = mqttClient.connected();
  doc["mac_link"] = macLinkStatus();
  doc["error"] = networkV2Error;
  doc["candidate_ssid"] = networkV2CandidateSsid();
  doc["candidate_result"] = wifiProfiles.lastCandidateResult;
  String out;
  serializeJson(doc, out);
  return out;
}

String networkV2DataJson() {
  if (bleDataKind == "networks") return networkV2CompactScanJson();
  return wifiProfiles.publicJson();
}

bool networkV2ApplyProvisioningCommand(JsonDocument& doc, String& error) {
  String action = doc["action"] | "";
  if (action == "scan") {
    bleDataKind = "networks";
    requestProfileScan(NETWORK_SCAN_PROVISIONING);
    return true;
  }
  if (action == "list_profiles") {
    bleDataKind = "profiles";
    return true;
  }
  if (action == "add_profile" || action == "update_profile") {
    String ssid = doc["ssid"] | "";
    String password = doc["password"] | "";
    bool open = doc["open"] | false;
    int priority = doc["priority"] | 50;
    String profileId = doc["profile_id"] | "";
    String brokerHostname = doc["broker_hostname"] | "";
    if (!ssid.length() || (!open && !password.length())) {
      error = "ssid_or_password_missing";
      return false;
    }
    if (!wifiProfiles.stageCandidate(ssid, open ? String("") : password, open, priority, "ble", profileId)) {
      error = wifiProfiles.count() >= WiFiProfileStore::MAX_PROFILES ? "profile_store_full" : "invalid_profile";
      return false;
    }
    if (brokerHostname.length()) networkConfig.rememberBroker("", networkConfig.mqttPort, brokerHostname);
    bleDataKind = "profiles";
    selectCandidateForConnection();
    return true;
  }
  if (action == "delete_profile") {
    if (!wifiProfiles.remove(String(doc["profile_id"] | ""))) { error = "profile_not_found"; return false; }
    bleDataKind = "profiles";
    return true;
  }
  if (action == "set_enabled") {
    if (!wifiProfiles.setEnabled(String(doc["profile_id"] | ""), doc["enabled"] | true)) { error = "profile_not_found"; return false; }
    bleDataKind = "profiles";
    return true;
  }
  if (action == "set_priority") {
    if (!wifiProfiles.setPriority(String(doc["profile_id"] | ""), doc["priority"] | 50)) { error = "profile_not_found"; return false; }
    bleDataKind = "profiles";
    return true;
  }
  if (action == "cancel") {
    if (wifiProfiles.candidatePending) wifiProfiles.rejectCandidate("cancelled_by_user");
    networkV2Phase = "ble_provisioning";
    networkV2Error = "cancelled_by_user";
    return true;
  }
  error = "unknown_action";
  return false;
}

String macLinkStatus() {
  return macLink.macAvailable() ? "ok" : (macLink.longOffline() ? "offline" : "stale");
}

void clearExpressionForReconnect(const String& reason, bool force = false) {
  if (force || expressionEngine.shouldClearForNetwork()) {
    expressionEngine.clear(reason);
    companionModeHint = reason.indexOf("network") >= 0 ? "networkError" : "normal";
    displaySourceHint = "face";
    if (mqttClient.connected()) publishPetState(true);
  }
}

void maintainExpressionConnectivityState() {
  String reason = networkReason();
  if (lastNetworkReasonValue.length() == 0) {
    lastNetworkReasonValue = reason;
  } else if (reason != lastNetworkReasonValue) {
    if (reason != "ok") {
      clearExpressionForReconnect(reason, false);
    } else if (lastNetworkReasonValue != "ok") {
      clearExpressionForReconnect("network_recovered", true);
    }
    lastNetworkReasonValue = reason;
  } else if (reason != "ok") {
    clearExpressionForReconnect(reason, false);
  }

  String link = macLinkStatus();
  if (lastMacLinkValue.length() == 0) {
    lastMacLinkValue = link;
  } else if (lastMacLinkValue != "ok" && link == "ok") {
    clearExpressionForReconnect("mac_link_recovered", true);
    lastMacLinkValue = link;
  } else if (link != lastMacLinkValue) {
    lastMacLinkValue = link;
  }
}

// ========================= MQTT Bridge =========================
const char* networkReason() {
  if (WiFi.status() != WL_CONNECTED) return "wifi_disconnected";
  if (!brokerDiscovery.resolved()) return "broker_discovery";
  if (!mqttClient.connected()) return mqttFailCount > 0 ? "mqtt_failed" : "mqtt_disconnected";
  if (!macLink.macAvailable()) return macLink.longOffline() ? "mac_offline" : "mac_stale";
  return "ok";
}

void publishPetState(bool retain) {
  StaticJsonDocument<4096> doc;
  doc["v"] = 1;
  doc["id"] = Config::DEVICE_ID;
  doc["fw"] = Config::FW_NAME;
  doc["fw_version"] = Config::FW_VERSION;
  doc["free_heap"] = ESP.getFreeHeap();
  doc["sketch_size"] = ESP.getSketchSize();
  doc["free_sketch_space"] = ESP.getFreeSketchSpace();
  doc["uptime_ms"] = millis();
  doc["ip"] = WiFi.localIP().toString();
  doc["rssi"] = WiFi.RSSI();
  doc["mqtt_host"] = networkConfig.mqttHost;
  doc["wifi_profile_count"] = wifiProfiles.count();
  doc["wifi_profile_id"] = wifiProfiles.activeProfileId;
  doc["wifi_profile_selection_reason"] = wifiProfiles.selectionReason;
  doc["wifi_ssid"] = WiFi.status() == WL_CONNECTED ? WiFi.SSID() : "";
  doc["candidate_ssid"] = networkV2CandidateSsid();
  doc["candidate_pending"] = networkV2CandidatePending();
  doc["candidate_result"] = wifiProfiles.lastCandidateResult;
  doc["candidate_error"] = wifiProfiles.lastCandidateError;
  doc["network_v2_phase"] = networkV2Phase;
  doc["network_v2_error"] = networkV2Error;
  doc["network_last_transition"] = networkV2LastTransition;
  doc["broker_discovery_state"] = brokerDiscovery.state;
  doc["broker_discovery_method"] = brokerDiscovery.method;
  doc["broker_instance"] = brokerDiscovery.instance;
  doc["broker_hostname"] = brokerDiscovery.hostname;
  doc["broker_address"] = brokerDiscovery.address;
  doc["broker_port"] = brokerDiscovery.port;
  doc["ble_provisioning"] = bleProvisioning.active;
  doc["ble_connected"] = bleProvisioning.clientConnected;
  doc["ble_authenticated"] = bleProvisioning.authenticated;
  doc["network_reason"] = networkReason();
  doc["config_portal"] = configPortal.active;
  doc["config_ap"] = Config::CONFIG_AP_SSID;
  doc["config_portal_reason"] = configPortal.reason;
  doc["config_portal_age_ms"] = configPortal.ageMs();
  doc["config_portal_timeout_ms"] = configPortal.timeoutMs;
  doc["config_portal_remaining_ms"] = configPortal.remainingMs();
  doc["onboarding_state"] = configPortal.onboardingState;
  doc["onboarding_state"] = networkV2Phase;
  doc["wifi_connect_state"] = configPortal.wifiConnectState;
  doc["last_wifi_error"] = configPortal.lastWifiError.length() ? configPortal.lastWifiError : networkConfig.lastApplyError;
  doc["mqtt_verification_state"] = configPortal.mqttVerificationState;
  doc["config_apply_result"] = wifiProfiles.lastCandidateResult;
  doc["fallback_reason"] = configPortal.fallbackReason;
  doc["last_successful_network_transition"] = networkConfig.lastSuccessfulTransition;
  doc["mac_link"] = macLink.macAvailable() ? "ok" : (macLink.longOffline() ? "offline" : "stale");
  doc["mood"] = moodName(faceEngine.mood);
  doc["current_mood"] = moodName(faceEngine.mood);
  doc["scene"] = sceneEngine.sceneName();
  doc["current_scene"] = sceneEngine.sceneName();
  doc["mood_reason"] = faceEngine.reason;
  doc["priority"] = faceEngine.priority;
  doc["screen_on"] = display.screenOn;
  doc["inactive_age_ms"] = screenPolicy.inactiveAgeMs();
  doc["screen_off_reason"] = screenPolicy.offReason;
  doc["fan_pct"] = fanController.fanPct;
  doc["last_mac_state_age_ms"] = macLink.stateAgeMs();
  doc["temp_c_seen"] = macLink.tempValid() ? macLink.tempC : -1;
  doc["mqtt_connected"] = mqttClient.connected();
  expressionEngine.addJson(doc, moodName(faceEngine.mood));
  doc["display_source"] = displaySourceHint;
  doc["last_display_source"] = displaySourceHint;
  doc["last_command_source"] = lastCommandSource;
  doc["last_manual_action_age_ms"] = lastManualActionMs ? (millis() - lastManualActionMs) : 0;
  char buf[3584];
  size_t n = serializeJson(doc, buf);
  mqttClient.publish("bkb/desk1/pet/state", (const uint8_t*)buf, n, retain);
}

void publishLegacyOnline(const char* status) {
  mqttClient.publish("bkb/desk1/state/online", status, true);
}

void publishTelemetry() {
  StaticJsonDocument<4096> doc;
  doc["v"] = 1;
  doc["id"] = Config::DEVICE_ID;
  doc["fw"] = Config::FW_NAME;
  doc["fw_version"] = Config::FW_VERSION;
  doc["uptime_ms"] = millis();
  doc["heap"] = ESP.getFreeHeap();
  doc["free_heap"] = ESP.getFreeHeap();
  doc["sketch_size"] = ESP.getSketchSize();
  doc["free_sketch_space"] = ESP.getFreeSketchSpace();
  doc["ip"] = WiFi.localIP().toString();
  doc["rssi"] = WiFi.RSSI();
  doc["mqtt_host"] = networkConfig.mqttHost;
  doc["wifi_profile_count"] = wifiProfiles.count();
  doc["wifi_profile_id"] = wifiProfiles.activeProfileId;
  doc["wifi_profile_selection_reason"] = wifiProfiles.selectionReason;
  doc["wifi_ssid"] = WiFi.status() == WL_CONNECTED ? WiFi.SSID() : "";
  doc["candidate_ssid"] = networkV2CandidateSsid();
  doc["candidate_pending"] = networkV2CandidatePending();
  doc["candidate_result"] = wifiProfiles.lastCandidateResult;
  doc["candidate_error"] = wifiProfiles.lastCandidateError;
  doc["network_v2_phase"] = networkV2Phase;
  doc["network_v2_error"] = networkV2Error;
  doc["network_last_transition"] = networkV2LastTransition;
  doc["broker_discovery_state"] = brokerDiscovery.state;
  doc["broker_discovery_method"] = brokerDiscovery.method;
  doc["broker_instance"] = brokerDiscovery.instance;
  doc["broker_hostname"] = brokerDiscovery.hostname;
  doc["broker_address"] = brokerDiscovery.address;
  doc["broker_port"] = brokerDiscovery.port;
  doc["ble_provisioning"] = bleProvisioning.active;
  doc["ble_connected"] = bleProvisioning.clientConnected;
  doc["ble_authenticated"] = bleProvisioning.authenticated;
  doc["network_reason"] = networkReason();
  doc["mqtt_connected"] = mqttClient.connected();
  doc["config_portal"] = configPortal.active;
  doc["config_ap"] = Config::CONFIG_AP_SSID;
  doc["config_portal_reason"] = configPortal.reason;
  doc["config_portal_age_ms"] = configPortal.ageMs();
  doc["config_portal_timeout_ms"] = configPortal.timeoutMs;
  doc["config_portal_remaining_ms"] = configPortal.remainingMs();
  doc["onboarding_state"] = networkV2Phase;
  doc["wifi_connect_state"] = configPortal.wifiConnectState;
  doc["last_wifi_error"] = configPortal.lastWifiError.length() ? configPortal.lastWifiError : networkConfig.lastApplyError;
  doc["mqtt_verification_state"] = configPortal.mqttVerificationState;
  doc["config_apply_result"] = wifiProfiles.lastCandidateResult;
  doc["fallback_reason"] = configPortal.fallbackReason;
  doc["last_successful_network_transition"] = networkConfig.lastSuccessfulTransition;
  doc["mood"] = moodName(faceEngine.mood);
  doc["current_mood"] = moodName(faceEngine.mood);
  doc["scene"] = sceneEngine.sceneName();
  doc["current_scene"] = sceneEngine.sceneName();
  doc["mood_reason"] = faceEngine.reason;
  doc["priority"] = faceEngine.priority;
  doc["screen_on"] = display.screenOn;
  doc["inactive_age_ms"] = screenPolicy.inactiveAgeMs();
  doc["screen_off_reason"] = screenPolicy.offReason;
  doc["fan_pct"] = fanController.fanPct;
  doc["last_mac_state_age_ms"] = macLink.stateAgeMs();
  doc["temp_c_seen"] = macLink.tempValid() ? macLink.tempC : -1;
  expressionEngine.addJson(doc, moodName(faceEngine.mood));
  doc["display_source"] = displaySourceHint;
  doc["last_display_source"] = displaySourceHint;
  doc["last_command_source"] = lastCommandSource;
  doc["last_manual_action_age_ms"] = lastManualActionMs ? (millis() - lastManualActionMs) : 0;
  char buf[3584];
  size_t n = serializeJson(doc, buf);
  mqttClient.publish("bkb/desk1/pet/telemetry", (const uint8_t*)buf, n, false);
}

void handleCompatTopic(const String& topic, JsonDocument& doc) {
  if (topic == "bkb/desk1/desired/display") {
    String l0 = doc["l0"] | "";
    String l1 = doc["l1"] | "";
    String l2 = doc["l2"] | "";
    String l3 = doc["l3"] | "";
    sceneEngine.showText(l0 + "\n" + l1 + "\n" + l2 + "\n" + l3, Config::COMPAT_VIEW_MS, "full", "v5");
  } else if (topic == "bkb/desk1/desired/system") {
    // Parse safely, but v6 policy takes over on the next face tick.
    const char* screen = doc["screen"] | "";
    if (String(screen) == "on") display.setScreen(true);
    else if (String(screen) == "off" && !macLink.macAvailable()) display.setScreen(false);
  } else if (topic == "bkb/desk1/desired/face") {
    // v5 retained face is accepted but not applied as authority.
  }
}

void mqttCallback(char* rawTopic, byte* payload, unsigned int length) {
  String topic(rawTopic);
  StaticJsonDocument<4096> doc;
  DeserializationError err = deserializeJson(doc, payload, length);
  if (err) return;

  if (topic == "bkb/desk1/mac/state") {
    macLink.handleState(doc);
  } else if (topic == "bkb/desk1/mac/heartbeat") {
    macLink.handleHeartbeat(doc);
  } else if (topic == "bkb/desk1/pet/config") {
    runtimeConfig.apply(doc);
  } else if (topic == "bkb/desk1/cmd/text") {
    String text = doc["text"] | "";
    String style = doc["style"] | "full";
    String source = doc["source"] | "mqtt";
    lastCommandSource = source;
    displaySourceHint = source;
    unsigned long durationMs = (unsigned long)(doc["duration_ms"] | Config::SCENE_DEFAULT_MS);
    if (text.length()) {
      sceneEngine.showText(text, durationMs, style, source);
      publishPetState(true);
    }
  } else if (topic == "bkb/desk1/cmd/bitmap") {
    int w = doc["w"] | 0;
    int h = doc["h"] | 0;
    String format = doc["format"] | "";
    String encoding = doc["encoding"] | "";
    unsigned long durationMs = (unsigned long)(doc["duration_ms"] | Config::SCENE_DEFAULT_MS);
    const char* data = doc["data"] | "";
    String id = doc["id"] | "";
    String source = doc["source"] | "console";
    lastCommandSource = source;
    displaySourceHint = source;
    if (w == 128 && h == 64 && format == "1bpp" && encoding == "base64" &&
        sceneEngine.showBitmapBase64(id, data, durationMs, source)) {
      publishPetState(true);
    }
  } else if (topic == "bkb/desk1/cmd/bitmap/page") {
    int w = doc["w"] | 0;
    int h = doc["h"] | 0;
    String format = doc["format"] | "";
    String encoding = doc["encoding"] | "";
    unsigned long durationMs = (unsigned long)(doc["duration_ms"] | Config::MIN_BITMAP_PAGE_MS);
    const char* data = doc["data"] | "";
    String id = doc["id"] | "";
    String source = doc["source"] | "console";
    lastCommandSource = source;
    displaySourceHint = source;
    int pageIndex = doc["page_index"] | 0;
    int pageCount = doc["page_count"] | 0;
    if (w == 128 && h == 64 && format == "1bpp" && encoding == "base64" &&
        sceneEngine.addBitmapPageBase64(id, pageIndex, pageCount, data, durationMs, source)) {
      publishPetState(true);
    }
  } else if (topic == "bkb/desk1/cmd/scene") {
    String scene = doc["scene"] | "";
    String source = doc["source"] | "console";
    lastCommandSource = source;
    displaySourceHint = source;
    unsigned long durationMs = (unsigned long)(doc["duration_ms"] | Config::SCENE_DEFAULT_MS);
    if (scene == "thinking") {
      sceneEngine.showThinking(durationMs, source);
      publishPetState(true);
    }
  } else if (topic == "bkb/desk1/cmd/device") {
    String action = doc["action"] | "";
    lastCommandSource = doc["source"] | "device";
    lastManualActionMs = millis();
    if (action == "wake" || action == "screen_on") {
      screenPolicy.wake(display);
      sceneEngine.showText("Mac-esp32\nawake", 2500, "bubble", "device");
      publishPetState(true);
    } else if (action == "screen_off") {
      sceneEngine.cancel();
      screenPolicy.requestManualOff(display);
      publishPetState(true);
    } else if (action == "clear_scene") {
      sceneEngine.cancel();
      screenPolicy.wake(display);
      publishPetState(true);
    } else if (action == "test_pattern") {
      screenPolicy.wake(display);
      sceneEngine.showText("Mac-esp32\nTEST\n128x64", 6000, "full", "device");
      publishPetState(true);
    } else if (action == "config_portal") {
      unsigned long timeout = (unsigned long)(doc["timeout_ms"] | Config::CONFIG_PORTAL_TIMEOUT_MS);
      configPortal.begin(networkConfig, display, "app_command", timeout);
      publishPetState(true);
    } else if (action == "config_portal_stop") {
      configPortal.stop(display, true);
      publishPetState(true);
    } else if (action == "config_portal_on") {
      unsigned long timeout = (unsigned long)(doc["timeout_ms"] | Config::CONFIG_PORTAL_TIMEOUT_MS);
      configPortal.begin(networkConfig, display, "app_command", timeout);
      publishPetState(true);
    } else if (action == "config_portal_off") {
      configPortal.stop(display, true);
      publishPetState(true);
    } else if (action == "ble_provisioning_on") {
      bleProvisioning.begin(display, Config::DEVICE_ID, "app_command");
      publishPetState(true);
    } else if (action == "ble_provisioning_off") {
      bleProvisioning.stopAdvertising();
      publishPetState(true);
    } else if (action == "profiles_rescan") {
      requestProfileScan(NETWORK_SCAN_PROVISIONING);
      publishPetState(true);
    } else if (action == "mode_hint") {
      String nextAccessory = String(doc["accessory"] | "none");
      bool critical = nextAccessory == "wifi" || nextAccessory == "network" || nextAccessory == "heat" || nextAccessory == "ota";
      if (String(networkReason()) != "ok" && !critical) {
        clearExpressionForReconnect(String(networkReason()), false);
      } else if (expressionEngine.apply(doc)) {
        companionModeHint = expressionEngine.mode;
        displaySourceHint = String(doc["source"] | "companion");
        screenPolicy.wake(display);
      }
      publishPetState(true);
    } else if (action == "clear_expression") {
      expressionEngine.clear("cleared");
      companionModeHint = "normal";
      publishPetState(true);
    } else if (action == "reboot") {
      publishPetState(true);
      delay(250);
      ESP.restart();
    }
  } else if (topic == "bkb/desk1/cmd/netconfig") {
    String ssid = doc["ssid"] | "";
    String pass = doc["password"] | "";
    String mqttHost = doc["mqtt_host"] | "";
    int mqttPort = doc["mqtt_port"] | Config::MQTT_PORT;
    bool openNetwork = doc["open_network"] | false;
    if (mqttHost.length()) networkConfig.rememberBroker(mqttHost, mqttPort);
    if (networkV2StageCandidate(ssid, openNetwork ? String("") : pass, openNetwork, 50, "mqtt")) {
      configPortal.begin(networkConfig, display, "mqtt_config", 0);
      publishPetState(true);
    }
  } else if (topic == "bkb/desk1/cmd/ota") {
    String token = doc["token"] | "";
    String action = doc["action"] | "";
    if (action == "set_token" && token.length() >= 8) {
      configPortal.saveOtaToken(token);
      publishPetState(true);
    }
  } else if (topic == "bkb/desk1/desired/system" || topic == "bkb/desk1/desired/face" || topic == "bkb/desk1/desired/display") {
    handleCompatTopic(topic, doc);
  }
}

bool connectMqtt() {
  if (!brokerDiscovery.resolved()) return false;
  String clientId = "bkb-desk-pet-v6-" + String((uint32_t)ESP.getEfuseMac(), HEX);
  Serial.printf("MQTT connecting to %s:%d\n", networkConfig.mqttHost.c_str(), networkConfig.mqttPort);
  if (!mqttClient.connect(clientId.c_str(), "bkb/desk1/state/online", 0, true, "offline")) {
    Serial.printf("MQTT connect failed state=%d\n", mqttClient.state());
    mqttFailCount++;
    configPortal.markMqttFailure("mqtt_connect_failed_" + String(mqttClient.state()));
    display.setScreen(true);
    display.drawText("MQTT fail", networkConfig.mqttHost, String(networkConfig.mqttPort), "check Mac IP");
    networkV2Phase = "mqtt_waiting";
    networkV2Error = "mqtt_connect_failed_" + String(mqttClient.state());
    if (mqttFailCount >= 3) {
      // A cached address can become stale after the Mac changes networks.
      // Re-run the Bonjour/stable-host discovery chain instead of retrying the
      // same dead IP indefinitely. Wi-Fi profiles remain untouched.
      mqttFailCount = 0;
      mqttRediscoveryCount++;
      brokerDiscovery.reset();
      brokerDiscovery.begin(Config::DEVICE_ID);
      brokerWaitStartedMs = millis();
      networkV2Phase = "broker_rediscovery";
      networkV2LastTransition = "mqtt_failed_broker_rediscovery";
      if (!bleProvisioning.active) bleProvisioning.begin(display, Config::DEVICE_ID, "mqtt_failed");
      if (mqttRediscoveryCount >= 3) {
        configPortal.begin(networkConfig, display, "mqtt_failed", Config::CONFIG_PORTAL_TIMEOUT_MS);
      }
    }
    return false;
  }
  mqttFailCount = 0;
  mqttRediscoveryCount = 0;
  mqttClient.subscribe("bkb/desk1/mac/state");
  mqttClient.subscribe("bkb/desk1/mac/heartbeat");
  mqttClient.subscribe("bkb/desk1/pet/config");
  mqttClient.subscribe("bkb/desk1/cmd/text");
  mqttClient.subscribe("bkb/desk1/cmd/bitmap");
  mqttClient.subscribe("bkb/desk1/cmd/bitmap/page");
  mqttClient.subscribe("bkb/desk1/cmd/scene");
  mqttClient.subscribe("bkb/desk1/cmd/device");
  mqttClient.subscribe("bkb/desk1/cmd/netconfig");
  mqttClient.subscribe("bkb/desk1/cmd/ota");
  mqttClient.subscribe("bkb/desk1/desired/system");
  mqttClient.subscribe("bkb/desk1/desired/face");
  mqttClient.subscribe("bkb/desk1/desired/display");
  configPortal.beginServer(networkConfig);
  configPortal.mqttVerificationState = "connected";
  configPortal.onboardingState = "maclink_waiting";
  networkV2Phase = "maclink_waiting";
  networkV2Error = "";
  expressionEngine.clear("mqtt_reconnected");
  companionModeHint = "normal";
  displaySourceHint = "face";
  lastNetworkReasonValue = networkReason();
  lastMacLinkValue = macLinkStatus();
  publishLegacyOnline("online");
  publishPetState(true);
  publishTelemetry();
  Serial.println("MQTT connected and v6 topics subscribed");
  return true;
}

String wifiFailureReason() {
  switch (WiFi.status()) {
    case WL_NO_SSID_AVAIL: return "ssid_not_found";
    case WL_CONNECT_FAILED: return "authentication_failed";
    case WL_CONNECTION_LOST: return "connection_lost";
    default: return "connect_timeout";
  }
}

void requestProfileScan(NetworkScanPurpose purpose) {
  if (networkScanPurpose != NETWORK_SCAN_NONE || WiFi.scanComplete() == WIFI_SCAN_RUNNING) return;
  networkScanPurpose = purpose;
  scannedCount = 0;
  WiFi.mode(configPortal.active ? WIFI_AP_STA : WIFI_STA);
  WiFi.scanDelete();
  WiFi.scanNetworks(true, true);
  networkV2Phase = purpose == NETWORK_SCAN_PROFILE_SELECTION ? "scanning_profiles" : "ble_provisioning";
  networkV2LastTransition = networkV2Phase;
}

void activateProfileForConnection(int index) {
  if (index < 0 || index >= WiFiProfileStore::MAX_PROFILES || !wifiProfiles.profiles[index].valid()) return;
  const WiFiProfile& profile = wifiProfiles.profiles[index];
  currentProfileIndex = index;
  attemptingCandidateProfile = false;
  networkConfig.wifiSsid = profile.ssid;
  networkConfig.wifiPass = profile.open ? String("") : profile.password;
  wifiConnectPhase = WIFI_PHASE_IDLE;
  wifiAttemptCount = 0;
  nextWifiAttemptMs = millis();
  networkV2Phase = "connecting_profile";
  networkV2LastTransition = "selected_profile:" + profile.id;
  networkV2Error = "";
}

void selectCandidateForConnection() {
  if (!wifiProfiles.candidatePending || !wifiProfiles.candidate.valid()) return;
  attemptingCandidateProfile = true;
  currentProfileIndex = -1;
  networkConfig.wifiSsid = wifiProfiles.candidate.ssid;
  networkConfig.wifiPass = wifiProfiles.candidate.open ? String("") : wifiProfiles.candidate.password;
  if (mqttClient.connected()) mqttClient.disconnect();
  brokerDiscovery.reset();
  WiFi.disconnect(false, false);
  wifiConnectPhase = WIFI_PHASE_IDLE;
  wifiAttemptCount = 0;
  profileAttemptCount = 0;
  profileAttemptPosition = 0;
  networkScanPurpose = NETWORK_SCAN_NONE;
  nextWifiAttemptMs = millis();
  networkV2Phase = "candidate_verifying";
  networkV2LastTransition = "candidate_submitted:" + wifiProfiles.candidate.id;
  networkV2Error = "";
  configPortal.onboardingState = "candidate_verifying";
  configPortal.timeoutMs = 0;
}

void beginNetworkRecovery(const String& error) {
  networkV2Phase = "all_profiles_failed";
  networkV2Error = error;
  networkV2LastTransition = "recovery:" + error;
  configPortal.begin(networkConfig, display, "profile_recovery", 0);
  if (!bleProvisioning.active) bleProvisioning.begin(display, Config::DEVICE_ID, "wifi_recovery");
  if (networkScanPurpose == NETWORK_SCAN_NONE) requestProfileScan(NETWORK_SCAN_PROVISIONING);
}

bool processCompletedWiFiScan(unsigned long now) {
  if (networkScanPurpose == NETWORK_SCAN_NONE) return false;
  int result = WiFi.scanComplete();
  if (result == WIFI_SCAN_RUNNING) return true;
  NetworkScanPurpose completedPurpose = networkScanPurpose;
  networkScanPurpose = NETWORK_SCAN_NONE;
  scannedCount = 0;
  if (result >= 0) {
    for (int i = 0; i < result && scannedCount < 16; i++) {
      String ssid = WiFi.SSID(i);
      if (!ssid.length()) continue;
      int existing = -1;
      for (int j = 0; j < scannedCount; j++) if (scannedSsid[j] == ssid) existing = j;
      if (existing >= 0) {
        if (WiFi.RSSI(i) > scannedRssi[existing]) scannedRssi[existing] = WiFi.RSSI(i);
        continue;
      }
      scannedSsid[scannedCount] = ssid;
      scannedRssi[scannedCount] = WiFi.RSSI(i);
      scannedSecure[scannedCount] = WiFi.encryptionType(i) != WIFI_AUTH_OPEN;
      scannedCount++;
    }
  }
  WiFi.scanDelete();
  if (completedPurpose == NETWORK_SCAN_PROVISIONING) {
    bleDataKind = "networks";
    networkV2Phase = WiFi.status() == WL_CONNECTED ? networkV2Phase : "ble_provisioning";
    bleProvisioning.refreshValues();
    return true;
  }
  if (result < 0) {
    beginNetworkRecovery("wifi_scan_failed");
    return true;
  }
  profileAttemptCount = wifiProfiles.buildAttemptOrder(scannedSsid, scannedRssi, scannedCount,
                                                        profileAttemptOrder, WiFiProfileStore::MAX_PROFILES);
  profileAttemptPosition = 0;
  if (profileAttemptCount == 0) {
    beginNetworkRecovery(wifiProfiles.enabledCount() == 0 ? "no_enabled_profiles" : "no_saved_profile_in_range");
    return true;
  }
  activateProfileForConnection(profileAttemptOrder[0]);
  return true;
}

bool validDhcpAddress() {
  String ip = WiFi.localIP().toString();
  return ip.length() && ip != "0.0.0.0" && !ip.startsWith("169.254.");
}

void startWiFiAttempt(unsigned long now) {
  clearExpressionForReconnect("wifi_disconnected", false);
  WiFi.mode(configPortal.active ? WIFI_AP_STA : WIFI_STA);
  WiFi.disconnect(false, false);
  if (networkConfig.usingOpenNetwork()) WiFi.begin(networkConfig.wifiSsid.c_str());
  else WiFi.begin(networkConfig.wifiSsid.c_str(), networkConfig.wifiPass.c_str());
  wifiConnectPhase = WIFI_PHASE_CONNECTING;
  wifiAttemptStartedMs = now;
  wifiAttemptCount++;
  configPortal.markWiFiConnecting(networkConfig.wifiSsid);
  networkV2Phase = attemptingCandidateProfile ? "candidate_verifying" : "connecting_profile";
  Serial.printf("WiFi async attempt %u to %s\n", wifiAttemptCount, networkConfig.wifiSsid.c_str());
  display.setScreen(true);
  display.drawText("Wi-Fi", "Connecting", networkConfig.wifiSsid, configPortal.active ? "AP stays online" : "");
}

void updateWiFi(unsigned long now) {
  if (processCompletedWiFiScan(now)) return;

  if (WiFi.status() == WL_CONNECTED) {
    if (!validDhcpAddress()) {
      networkV2Phase = "dhcp_waiting";
      if (now - wifiAttemptStartedMs < Config::WIFI_CONNECT_TIMEOUT_MS) return;
      WiFi.disconnect(false, false);
      wifiConnectPhase = WIFI_PHASE_CONNECTING;
      networkV2Error = "dhcp_timeout";
      return;
    }
    if (wifiConnectPhase != WIFI_PHASE_CONNECTED) {
      wifiConnectPhase = WIFI_PHASE_CONNECTED;
      wifiAttemptCount = 0;
      lastWifiAttemptError = "";
      if (attemptingCandidateProfile) {
        currentProfileIndex = wifiProfiles.commitCandidate(WiFi.RSSI());
        attemptingCandidateProfile = false;
        networkV2LastTransition = "candidate_wifi_verified";
      } else {
        wifiProfiles.recordSuccess(currentProfileIndex, WiFi.RSSI(), "priority_rssi_recent_success");
      }
      configPortal.markWiFiConnected(WiFi.localIP().toString());
      mqttFailCount = 0;
      mqttRediscoveryCount = 0;
      networkV2Phase = "dhcp_ready";
      networkV2Error = "";
      brokerDiscovery.begin(Config::DEVICE_ID);
      brokerWaitStartedMs = now;
      Serial.printf("WiFi OK ip=%s rssi=%d\n", WiFi.localIP().toString().c_str(), WiFi.RSSI());
      display.drawText("Wi-Fi OK", WiFi.localIP().toString(), "Finding Mac", "Bonjour");
    }
    return;
  }

  clearExpressionForReconnect("wifi_disconnected", false);
  if (wifiConnectPhase == WIFI_PHASE_CONNECTED) {
    brokerDiscovery.reset();
    if (mqttClient.connected()) mqttClient.disconnect();
    wifiConnectPhase = WIFI_PHASE_IDLE;
    requestProfileScan(NETWORK_SCAN_PROFILE_SELECTION);
    return;
  }

  if (wifiConnectPhase == WIFI_PHASE_CONNECTING) {
    wl_status_t status = WiFi.status();
    bool terminalFailure = status == WL_NO_SSID_AVAIL || status == WL_CONNECT_FAILED;
    if (!terminalFailure && now - wifiAttemptStartedMs < Config::WIFI_CONNECT_TIMEOUT_MS) return;

    lastWifiAttemptError = wifiFailureReason();
    configPortal.markWiFiFailure(lastWifiAttemptError);
    Serial.printf("WiFi attempt failed: %s\n", lastWifiAttemptError.c_str());
    WiFi.disconnect(false, false);
    wifiConnectPhase = WIFI_PHASE_IDLE;
    configPortal.begin(networkConfig, display, networkConfig.pending ? "candidate_failed" : "wifi_failed", 0);
    display.drawText("Wi-Fi fail", lastWifiAttemptError, "Setup AP", Config::CONFIG_AP_SSID);

    if (attemptingCandidateProfile && wifiAttemptCount >= Config::PENDING_WIFI_MAX_ATTEMPTS) {
      String failedSsid = wifiProfiles.candidate.ssid;
      wifiProfiles.rejectCandidate(lastWifiAttemptError);
      attemptingCandidateProfile = false;
      networkV2Error = lastWifiAttemptError;
      configPortal.markFallback(lastWifiAttemptError + ":" + failedSsid);
      wifiAttemptCount = 0;
      requestProfileScan(NETWORK_SCAN_PROFILE_SELECTION);
      display.drawText("Config failed", lastWifiAttemptError, "AP kept", "try again");
      return;
    }
    if (!attemptingCandidateProfile) {
      wifiProfiles.recordFailure(currentProfileIndex, lastWifiAttemptError);
      profileAttemptPosition++;
      if (profileAttemptPosition < profileAttemptCount) {
        activateProfileForConnection(profileAttemptOrder[profileAttemptPosition]);
        return;
      }
      beginNetworkRecovery(lastWifiAttemptError);
      nextWifiAttemptMs = now + Config::WIFI_PORTAL_RETRY_MS;
      return;
    }
    nextWifiAttemptMs = now + Config::WIFI_RETRY_MS;
    return;
  }

  if ((long)(now - nextWifiAttemptMs) >= 0) {
    if (attemptingCandidateProfile || currentProfileIndex >= 0) startWiFiAttempt(now);
    else requestProfileScan(NETWORK_SCAN_PROFILE_SELECTION);
  }
}

// ========================= Arduino lifecycle =========================
void setup() {
  Serial.begin(115200);
  delay(300);
  Serial.printf("Mac-esp32 control center boot %s\n", Config::FW_VERSION);
  networkConfig.begin();
  Serial.printf("OLED CS=%d DC=%d RST=%d FAN_PWM_PIN=%d MQTT_HOST=%s\n",
                Config::OLED_CS, Config::OLED_DC, Config::OLED_RST,
                Config::FAN_PWM_PIN, networkConfig.mqttHost.c_str());
  runtimeConfig.begin();
  display.begin();
  fanController.begin();
  wifiProfiles.begin(networkConfig.knownGoodSsid, networkConfig.knownGoodPass);
  if (networkConfig.pending) {
    wifiProfiles.stageCandidate(networkConfig.wifiSsid, networkConfig.wifiPass,
                                networkConfig.wifiPass.length() == 0, 60, "rc2_pending_migration");
    networkConfig.retireLegacyPending();
  }
  // WebServer::begin() requires the lwIP TCP/IP mailbox to exist. Network V2
  // starts the recovery server before the first asynchronous profile attempt,
  // so explicitly initialize the Wi-Fi stack first.
  WiFi.mode(WIFI_STA);
  configPortal.beginServer(networkConfig);
  bleProvisioning.begin(display, Config::DEVICE_ID, "standby");
  mqttClient.setServer(networkConfig.mqttHost.c_str(), networkConfig.mqttPort);
  mqttClient.setCallback(mqttCallback);
  mqttClient.setBufferSize(4096);
  if (wifiProfiles.candidatePending) selectCandidateForConnection();
  else requestProfileScan(NETWORK_SCAN_PROFILE_SELECTION);
  nextWifiAttemptMs = millis();
}

void loop() {
  unsigned long now = millis();
  configPortal.loop(display);
  bleProvisioning.loop(now);
  if (configPortal.otaActive) {
    return;
  }

  updateWiFi(now);
  if (WiFi.status() == WL_CONNECTED && !brokerDiscovery.resolved()) {
    if (brokerDiscovery.loop(now, networkConfig.brokerHostname, networkConfig.knownGoodMqttHost,
                             networkConfig.knownGoodMqttPort)) {
      networkConfig.rememberBroker(brokerDiscovery.address, brokerDiscovery.port, brokerDiscovery.hostname);
      mqttClient.setServer(networkConfig.mqttHost.c_str(), networkConfig.mqttPort);
      networkV2Phase = "mqtt_waiting";
      networkV2LastTransition = "broker_resolved:" + brokerDiscovery.method;
    }
    if (!brokerDiscovery.resolved() && brokerWaitStartedMs && now - brokerWaitStartedMs >= 30000UL && !bleProvisioning.active) {
      bleProvisioning.begin(display, Config::DEVICE_ID, "broker_unavailable");
    }
  }
  if (WiFi.status() == WL_CONNECTED && brokerDiscovery.resolved() && !mqttClient.connected() && now - lastMqttAttemptMs > 2500) {
    lastMqttAttemptMs = now;
    connectMqtt();
  }
  if (mqttClient.connected()) mqttClient.loop();
  maintainExpressionConnectivityState();

  if (mqttClient.connected() && macLink.macAvailable() && networkV2Phase != "completed") {
    networkV2Phase = "completed";
    networkV2Error = "";
    networkV2LastTransition = "wifi_mqtt_maclink_verified";
    wifiProfiles.markNetworkComplete(networkV2LastTransition);
    configPortal.markComplete(networkConfig);
    publishPetState(true);
    bleProvisioning.scheduleStopAfterCompletion();
  }

  if (mqttClient.connected() && !macLink.macAvailable() && now - lastNetworkHintMs >= 15000) {
    lastNetworkHintMs = now;
    display.setScreen(true);
    display.drawText("Mac stale", "age ms", String(macLink.stateAgeMs()), "Node-RED?");
  }

  expressionEngine.update(now);
  bool sceneCurrentlyActive = sceneEngine.active(now);
  faceEngine.updateDecision(macLink, runtimeConfig, sceneEngine.sceneMood(), sceneCurrentlyActive);
  if (sceneEngine.shouldYieldToFace(faceEngine.mood)) sceneEngine.cancel();

  fanController.update(macLink, runtimeConfig, mqttClient.connected());
  bool fanFailsafe = fanController.targetPct >= runtimeConfig.failsafePct && !macLink.longOffline();
  screenPolicy.update(display, faceEngine, sceneEngine, runtimeConfig, macLink, fanFailsafe);

  bool sceneActive = display.screenOn && sceneEngine.render(display, now);
  if (display.screenOn && !sceneActive && now - lastFaceFrameMs >= Config::FACE_FRAME_MS) {
    lastFaceFrameMs = now;
    if (expressionEngine.ownsFaceLayer(now, sceneEngine.sceneName())) {
      expressionEngine.drawExpressionFace(display, faceEngine.mood, now, sceneEngine.sceneName());
    } else {
      faceEngine.draw(display);
    }
  }

  if (mqttClient.connected() && now - lastLegacyOnlineMs >= Config::LEGACY_ONLINE_MS) {
    lastLegacyOnlineMs = now;
    publishLegacyOnline("online");
  }

  if (mqttClient.connected() && now - lastPetStateMs >= Config::PET_STATE_MS) {
    lastPetStateMs = now;
    publishPetState(true);
  }
  if (mqttClient.connected() && now - lastTelemetryMs >= Config::TELEMETRY_MS) {
    lastTelemetryMs = now;
    publishTelemetry();
  }
}
