#pragma once

#include <NimBLEDevice.h>
#include <ESPmDNS.h>
#include <mdns.h>

// Implemented by the sketch. BLE transport deliberately delegates network
// decisions so GATT callbacks never own the Wi-Fi/MQTT state machine.
String networkV2StatusJson();
String networkV2DataJson();
bool networkV2ApplyProvisioningCommand(JsonDocument& doc, String& error);
bool networkV2StageCandidate(const String& ssid, const String& password, bool open, int priority,
                             const String& source, const String& profileId = "");
bool networkV2CandidatePending();
String networkV2CandidateSsid();
String networkV2ScanJson(bool requestScan);
bool networkV2ScanInProgress();

struct WiFiProfile {
  String id;
  String ssid;
  String password;
  String source;
  String lastFailure;
  bool open = false;
  bool enabled = true;
  int priority = 50;
  int failureCount = 0;
  int lastRssi = -127;
  uint32_t successSequence = 0;
  uint32_t version = 1;

  bool valid() const { return id.length() && ssid.length(); }
};

class WiFiProfileStore {
public:
  static const uint8_t MAX_PROFILES = 5;
  WiFiProfile profiles[MAX_PROFILES];
  WiFiProfile candidate;
  bool candidatePending = false;
  String activeProfileId = "";
  String selectionReason = "boot";
  String lastCandidateResult = "none";
  String lastCandidateError = "";

  void begin(const String& legacySsid, const String& legacyPass) {
    prefs.begin("bkb-wifi-v2", false);
    successSequence = prefs.getULong("success_seq", 0);
    activeProfileId = prefs.getString("active_id", "");
    lastCandidateResult = prefs.getString("cand_result", "none");
    lastCandidateError = prefs.getString("cand_error", "");
    for (uint8_t i = 0; i < MAX_PROFILES; i++) loadProfile(i);
    loadCandidate();

    if (count() == 0 && usableLegacySsid(legacySsid)) {
      WiFiProfile migrated;
      migrated.id = makeId();
      migrated.ssid = legacySsid;
      migrated.password = legacyPass;
      migrated.open = legacyPass.length() == 0;
      migrated.enabled = true;
      migrated.priority = 50;
      migrated.source = "rc2_migration";
      profiles[0] = migrated;
      saveProfile(0);
      activeProfileId = migrated.id;
      prefs.putString("active_id", activeProfileId);
    }
  }

  int count() const {
    int result = 0;
    for (uint8_t i = 0; i < MAX_PROFILES; i++) if (profiles[i].valid()) result++;
    return result;
  }

  int enabledCount() const {
    int result = 0;
    for (uint8_t i = 0; i < MAX_PROFILES; i++) if (profiles[i].valid() && profiles[i].enabled) result++;
    return result;
  }

  int activeIndex() const { return findById(activeProfileId); }

  int findById(const String& id) const {
    if (!id.length()) return -1;
    for (uint8_t i = 0; i < MAX_PROFILES; i++) if (profiles[i].id == id) return i;
    return -1;
  }

  int findBySsid(const String& ssid) const {
    for (uint8_t i = 0; i < MAX_PROFILES; i++) if (profiles[i].valid() && profiles[i].ssid == ssid) return i;
    return -1;
  }

  bool stageCandidate(const String& ssid, const String& password, bool open, int priority,
                      const String& source, const String& requestedId = "") {
    String cleanSsid = ssid;
    cleanSsid.trim();
    if (!cleanSsid.length() || (!open && !password.length())) return false;
    int existing = requestedId.length() ? findById(requestedId) : findBySsid(cleanSsid);
    if (existing < 0 && count() >= MAX_PROFILES) return false;

    candidate = WiFiProfile();
    candidate.id = existing >= 0 ? profiles[existing].id : makeId();
    candidate.ssid = cleanSsid;
    candidate.password = open ? String("") : password;
    candidate.open = open;
    candidate.enabled = true;
    candidate.priority = constrain(priority, 0, 100);
    candidate.source = source.length() ? source : "provisioning";
    candidate.version = existing >= 0 ? profiles[existing].version + 1 : 1;
    candidatePending = true;
    lastCandidateResult = "pending";
    lastCandidateError = "";
    saveCandidate();
    return true;
  }

  int commitCandidate(int rssi) {
    if (!candidatePending || !candidate.valid()) return -1;
    int target = findById(candidate.id);
    if (target < 0) target = firstFreeIndex();
    if (target < 0) return -1;
    candidate.lastRssi = rssi;
    candidate.failureCount = 0;
    candidate.lastFailure = "";
    candidate.successSequence = ++successSequence;
    profiles[target] = candidate;
    activeProfileId = candidate.id;
    saveProfile(target);
    prefs.putULong("success_seq", successSequence);
    prefs.putString("active_id", activeProfileId);
    lastCandidateResult = "wifi_verified";
    lastCandidateError = "";
    clearCandidateKeys();
    return target;
  }

  void rejectCandidate(const String& error) {
    lastCandidateResult = "failed";
    lastCandidateError = error;
    prefs.putString("cand_result", lastCandidateResult);
    prefs.putString("cand_error", lastCandidateError);
    clearCandidateKeys(false);
  }

  void markNetworkComplete(const String& transition) {
    lastCandidateResult = "completed";
    lastCandidateError = "";
    selectionReason = transition;
    prefs.putString("cand_result", lastCandidateResult);
    prefs.putString("cand_error", "");
  }

  bool remove(const String& id) {
    int index = findById(id);
    if (index < 0) return false;
    clearProfile(index);
    if (activeProfileId == id) {
      activeProfileId = "";
      prefs.putString("active_id", "");
    }
    return true;
  }

  bool setEnabled(const String& id, bool enabled) {
    int index = findById(id);
    if (index < 0) return false;
    profiles[index].enabled = enabled;
    profiles[index].version++;
    saveProfile(index);
    return true;
  }

  bool setPriority(const String& id, int priority) {
    int index = findById(id);
    if (index < 0) return false;
    profiles[index].priority = constrain(priority, 0, 100);
    profiles[index].version++;
    saveProfile(index);
    return true;
  }

  void recordSuccess(int index, int rssi, const String& why) {
    if (index < 0 || index >= MAX_PROFILES || !profiles[index].valid()) return;
    profiles[index].lastRssi = rssi;
    profiles[index].failureCount = 0;
    profiles[index].lastFailure = "";
    profiles[index].successSequence = ++successSequence;
    activeProfileId = profiles[index].id;
    selectionReason = why;
    saveProfile(index);
    prefs.putULong("success_seq", successSequence);
    prefs.putString("active_id", activeProfileId);
  }

  void recordFailure(int index, const String& error) {
    if (index < 0 || index >= MAX_PROFILES || !profiles[index].valid()) return;
    profiles[index].failureCount++;
    profiles[index].lastFailure = error;
    saveProfile(index);
  }

  int buildAttemptOrder(const String scannedSsid[], const int scannedRssi[], int scannedCount,
                        int out[], int maxOut) {
    struct Ranked { int index; long score; } ranked[MAX_PROFILES];
    int rankedCount = 0;
    for (uint8_t i = 0; i < MAX_PROFILES; i++) {
      if (!profiles[i].valid() || !profiles[i].enabled) continue;
      int rssi = -127;
      bool available = false;
      for (int s = 0; s < scannedCount; s++) {
        if (scannedSsid[s] == profiles[i].ssid) {
          available = true;
          rssi = max(rssi, scannedRssi[s]);
        }
      }
      if (!available) continue;
      long score = (long)profiles[i].priority * 100000L +
                   (long)profiles[i].successSequence * 10L +
                   (long)(rssi + 127) - (long)profiles[i].failureCount * 500L;
      ranked[rankedCount++] = {(int)i, score};
    }
    for (int i = 0; i < rankedCount - 1; i++) {
      for (int j = i + 1; j < rankedCount; j++) {
        if (ranked[j].score > ranked[i].score) {
          Ranked tmp = ranked[i]; ranked[i] = ranked[j]; ranked[j] = tmp;
        }
      }
    }
    int countOut = min(rankedCount, maxOut);
    for (int i = 0; i < countOut; i++) out[i] = ranked[i].index;
    if (countOut > 0) {
      selectionReason = "priority_rssi_recent_success";
      profiles[out[0]].lastRssi = rssiFor(profiles[out[0]].ssid, scannedSsid, scannedRssi, scannedCount);
    }
    return countOut;
  }

  String publicJson() const {
    // GATT attributes are limited to 512 bytes. Keep profile metadata compact;
    // passwords and verbose diagnostics never leave NVS through BLE.
    DynamicJsonDocument doc(768);
    doc["v"] = 2;
    doc["c"] = count();
    doc["a"] = activeProfileId;
    doc["q"] = candidatePending;
    doc["r"] = lastCandidateResult;
    JsonArray list = doc.createNestedArray("p");
    for (uint8_t i = 0; i < MAX_PROFILES; i++) {
      if (!profiles[i].valid()) continue;
      // Positional encoding keeps five maximum-length SSIDs below the
      // characteristic limit: [id, ssid, open, enabled, priority, active].
      JsonArray item = list.createNestedArray();
      item.add(profiles[i].id);
      item.add(profiles[i].ssid);
      item.add(profiles[i].open);
      item.add(profiles[i].enabled);
      item.add(profiles[i].priority);
      item.add(profiles[i].id == activeProfileId);
    }
    String out;
    serializeJson(doc, out);
    return out;
  }

private:
  Preferences prefs;
  uint32_t successSequence = 0;

  String key(uint8_t index, const char* suffix) const { return "p" + String(index) + suffix; }

  void loadProfile(uint8_t index) {
    WiFiProfile item;
    item.id = prefs.getString(key(index, "id").c_str(), "");
    if (!item.id.length()) { profiles[index] = WiFiProfile(); return; }
    item.ssid = prefs.getString(key(index, "ssid").c_str(), "");
    item.password = prefs.getString(key(index, "pass").c_str(), "");
    item.open = prefs.getBool(key(index, "open").c_str(), item.password.length() == 0);
    item.enabled = prefs.getBool(key(index, "en").c_str(), true);
    item.priority = prefs.getInt(key(index, "prio").c_str(), 50);
    item.successSequence = prefs.getULong(key(index, "okseq").c_str(), 0);
    item.lastFailure = prefs.getString(key(index, "fail").c_str(), "");
    item.failureCount = prefs.getInt(key(index, "fcnt").c_str(), 0);
    item.lastRssi = prefs.getInt(key(index, "rssi").c_str(), -127);
    item.source = prefs.getString(key(index, "src").c_str(), "unknown");
    item.version = prefs.getULong(key(index, "ver").c_str(), 1);
    profiles[index] = item;
  }

  void saveProfile(uint8_t index) {
    const WiFiProfile& item = profiles[index];
    prefs.putString(key(index, "id").c_str(), item.id);
    prefs.putString(key(index, "ssid").c_str(), item.ssid);
    prefs.putString(key(index, "pass").c_str(), item.password);
    prefs.putBool(key(index, "open").c_str(), item.open);
    prefs.putBool(key(index, "en").c_str(), item.enabled);
    prefs.putInt(key(index, "prio").c_str(), item.priority);
    prefs.putULong(key(index, "okseq").c_str(), item.successSequence);
    prefs.putString(key(index, "fail").c_str(), item.lastFailure.substring(0, 60));
    prefs.putInt(key(index, "fcnt").c_str(), item.failureCount);
    prefs.putInt(key(index, "rssi").c_str(), item.lastRssi);
    prefs.putString(key(index, "src").c_str(), item.source.substring(0, 24));
    prefs.putULong(key(index, "ver").c_str(), item.version);
  }

  void clearProfile(uint8_t index) {
    const char* suffixes[] = {"id","ssid","pass","open","en","prio","okseq","fail","fcnt","rssi","src","ver"};
    for (const char* suffix : suffixes) prefs.remove(key(index, suffix).c_str());
    profiles[index] = WiFiProfile();
  }

  void loadCandidate() {
    candidatePending = prefs.getBool("cand_pending", false);
    if (!candidatePending) return;
    candidate.id = prefs.getString("cand_id", "");
    candidate.ssid = prefs.getString("cand_ssid", "");
    candidate.password = prefs.getString("cand_pass", "");
    candidate.open = prefs.getBool("cand_open", candidate.password.length() == 0);
    candidate.enabled = true;
    candidate.priority = prefs.getInt("cand_prio", 50);
    candidate.source = prefs.getString("cand_src", "recovery");
    candidate.version = prefs.getULong("cand_ver", 1);
    if (!candidate.valid()) rejectCandidate("invalid_candidate_after_restart");
  }

  void saveCandidate() {
    prefs.putBool("cand_pending", true);
    prefs.putString("cand_id", candidate.id);
    prefs.putString("cand_ssid", candidate.ssid);
    prefs.putString("cand_pass", candidate.password);
    prefs.putBool("cand_open", candidate.open);
    prefs.putInt("cand_prio", candidate.priority);
    prefs.putString("cand_src", candidate.source.substring(0, 24));
    prefs.putULong("cand_ver", candidate.version);
    prefs.putString("cand_result", lastCandidateResult);
    prefs.putString("cand_error", "");
  }

  void clearCandidateKeys(bool updateResult = true) {
    candidatePending = false;
    prefs.putBool("cand_pending", false);
    const char* keys[] = {"cand_id","cand_ssid","cand_pass","cand_open","cand_prio","cand_src","cand_ver"};
    for (const char* item : keys) prefs.remove(item);
    if (updateResult) {
      prefs.putString("cand_result", lastCandidateResult);
      prefs.putString("cand_error", lastCandidateError);
    }
    candidate = WiFiProfile();
  }

  int firstFreeIndex() const {
    for (uint8_t i = 0; i < MAX_PROFILES; i++) if (!profiles[i].valid()) return i;
    return -1;
  }

  int rssiFor(const String& ssid, const String scannedSsid[], const int scannedRssi[], int scannedCount) const {
    int rssi = -127;
    for (int i = 0; i < scannedCount; i++) if (scannedSsid[i] == ssid) rssi = max(rssi, scannedRssi[i]);
    return rssi;
  }

  bool usableLegacySsid(String value) const {
    value.trim();
    return value.length() && value != "YOUR_WIFI_SSID";
  }

  String makeId() const {
    return String((uint32_t)esp_random(), HEX) + String((uint16_t)(esp_random() & 0xFFFF), HEX);
  }
};

class BrokerDiscovery {
public:
  String state = "idle";
  String method = "none";
  String instance = "";
  String hostname = "";
  String address = "";
  uint16_t port = 1883;
  String error = "";

  void begin(const String& deviceId) {
    reset();
    String localName = "mac-esp32-" + deviceId;
    if (!MDNS.begin(localName.c_str())) {
      state = "mdns_start_failed";
      error = "mdns_start_failed";
      return;
    }
    state = "discovering_broker";
    nextQueryMs = millis();
  }

  void reset() {
    if (search) {
      mdns_query_async_delete(search);
      search = nullptr;
    }
    MDNS.end();
    state = "idle";
    method = "none";
    instance = "";
    hostname = "";
    address = "";
    error = "";
    attemptCount = 0;
    stableHostnameTried = false;
    nextQueryMs = 0;
  }

  bool loop(unsigned long now, const String& stableHostname, const String& lastKnownIp, uint16_t fallbackPort) {
    if (resolved()) return true;
    if (search) {
      mdns_result_t* results = nullptr;
      if (!mdns_query_async_get_results(search, 0, &results)) return false;
      mdns_query_async_delete(search);
      search = nullptr;
      bool wasHostQuery = method == "stable_hostname";
      bool accepted = wasHostQuery ? consumeHostResults(results) : consumeServiceResults(results);
      mdns_query_results_free(results);
      if (accepted) return true;
      attemptCount++;
      nextQueryMs = now + 3000;
      state = "broker_not_found";
      error = wasHostQuery ? "stable_hostname_not_found" : "bonjour_service_not_found";
      method = "none";
    }

    if ((long)(now - nextQueryMs) < 0) return false;
    if (attemptCount < 3) {
      state = "discovering_broker";
      search = mdns_query_async_new(nullptr, "_mac-esp32-mqtt", "_tcp", MDNS_TYPE_PTR, 2500, 4, nullptr);
      if (!search) {
        attemptCount++;
        error = "bonjour_query_start_failed";
        nextQueryMs = now + 3000;
      }
      return false;
    }

    if (!stableHostnameTried && stableHostname.length() && startHostQuery(stableHostname)) {
      stableHostnameTried = true;
      state = "resolving_stable_hostname";
      method = "stable_hostname";
      hostname = stableHostname;
      port = fallbackPort;
      return false;
    }
    if (validFallbackIp(lastKnownIp)) {
      method = "last_known_ip";
      address = lastKnownIp;
      port = fallbackPort;
      state = "broker_resolved";
      error = "bonjour_failed_used_last_known_ip";
      return true;
    }
    state = "broker_waiting";
    error = "no_broker_fallback";
    nextQueryMs = now + 10000;
    attemptCount = 0;
    stableHostnameTried = false;
    return false;
  }

  bool resolved() const { return state == "broker_resolved" && address.length() && port > 0; }

private:
  mdns_search_once_t* search = nullptr;
  unsigned long nextQueryMs = 0;
  uint8_t attemptCount = 0;
  bool stableHostnameTried = false;

  bool consumeServiceResults(mdns_result_t* result) {
    for (mdns_result_t* current = result; current; current = current->next) {
      if (txtValue(current, "project") != "mac-esp32-console" || txtValue(current, "protocol") != "2") continue;
      String ip = firstIPv4(current->addr);
      if (!ip.length() || current->port == 0) continue;
      instance = current->instance_name ? String(current->instance_name) : "MacESP32Console";
      hostname = current->hostname ? String(current->hostname) : "";
      address = ip;
      port = current->port;
      method = "bonjour_service";
      state = "broker_resolved";
      error = "";
      return true;
    }
    return false;
  }

  bool consumeHostResults(mdns_result_t* result) {
    for (mdns_result_t* current = result; current; current = current->next) {
      String ip = firstIPv4(current->addr);
      if (!ip.length()) continue;
      address = ip;
      state = "broker_resolved";
      error = "bonjour_service_failed_used_stable_hostname";
      return true;
    }
    return false;
  }

  bool startHostQuery(String stableHostname) {
    stableHostname.replace(".local.", "");
    stableHostname.replace(".local", "");
    if (!stableHostname.length()) return false;
    search = mdns_query_async_new(stableHostname.c_str(), nullptr, nullptr, MDNS_TYPE_A, 2500, 1, nullptr);
    return search != nullptr;
  }

  String txtValue(mdns_result_t* result, const char* key) const {
    if (!result || !result->txt) return "";
    for (size_t i = 0; i < result->txt_count; i++) {
      if (result->txt[i].key && strcmp(result->txt[i].key, key) == 0) {
        return result->txt[i].value ? String(result->txt[i].value) : String("");
      }
    }
    return "";
  }

  String firstIPv4(mdns_ip_addr_t* item) const {
    for (mdns_ip_addr_t* current = item; current; current = current->next) {
      if (current->addr.type != ESP_IPADDR_TYPE_V4) continue;
      IPAddress ip(current->addr.u_addr.ip4.addr);
      return ip.toString();
    }
    return "";
  }

  bool validFallbackIp(const String& value) const {
    return value.length() && value != "0.0.0.0" && !value.startsWith("127.") && !value.startsWith("169.254.");
  }
};

class BLEProvisioningTransport {
public:
  bool active = false;
  bool clientConnected = false;
  bool authenticated = false;
  String reason = "";
  String sessionId = "";
  uint32_t passkey = 0;
  unsigned long startedAtMs = 0;

  void begin(DisplayEngine& targetDisplay, const String& deviceId, const String& why) {
    display = &targetDisplay;
    reason = why;
    sessionId = String((uint32_t)esp_random(), HEX);
    passkey = 100000 + (esp_random() % 900000);
    startedAtMs = millis();
    authenticated = false;

    if (!initialized) {
      NimBLEDevice::init(("MacESP32-" + deviceId).c_str());
      NimBLEDevice::setMTU(247);
      NimBLEDevice::setSecurityPasskey(passkey);
      NimBLEDevice::setSecurityIOCap(BLE_HS_IO_DISPLAY_ONLY);
      NimBLEDevice::setSecurityAuth(true, true, true);
      server = NimBLEDevice::createServer();
      serverCallbacks = new ServerCallbacks(this);
      server->setCallbacks(serverCallbacks);
      NimBLEService* service = server->createService("3f6a0001-4f31-4d43-4553-503332000001");
      statusCharacteristic = service->createCharacteristic(
        "3f6a0002-4f31-4d43-4553-503332000001", NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY, 512);
      dataCharacteristic = service->createCharacteristic(
        "3f6a0003-4f31-4d43-4553-503332000001", NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::READ_ENC, 512);
      commandCharacteristic = service->createCharacteristic(
        "3f6a0004-4f31-4d43-4553-503332000001",
        NIMBLE_PROPERTY::WRITE | NIMBLE_PROPERTY::WRITE_ENC, 244);
      statusCallbacks = new StatusCallbacks(this);
      commandCallbacks = new CommandCallbacks(this);
      statusCharacteristic->setCallbacks(statusCallbacks);
      dataCharacteristic->setCallbacks(statusCallbacks);
      commandCharacteristic->setCallbacks(commandCallbacks);
      service->start();
      NimBLEAdvertising* advertising = NimBLEDevice::getAdvertising();
      advertising->addServiceUUID(service->getUUID());
      advertising->setScanResponse(true);
      initialized = true;
    } else {
      NimBLEDevice::setSecurityPasskey(passkey);
    }

    active = true;
    stopAtMs = 0;
    refreshValues();
    NimBLEDevice::startAdvertising();
    if (why != "standby") displayPairingCode();
  }

  void stopAdvertising() {
    if (!initialized) return;
    NimBLEDevice::stopAdvertising();
    active = false;
    reason = "completed";
  }

  void scheduleStopAfterCompletion() {
    if (!active) return;
    reason = "completed";
    stopAtMs = millis() + 15000UL;
    refreshValues();
    if (statusCharacteristic && clientConnected) statusCharacteristic->notify();
  }

  void loop(unsigned long now) {
    if (!active) return;
    if (stopAtMs && (long)(now - stopAtMs) >= 0) {
      stopAtMs = 0;
      stopAdvertising();
      return;
    }
    if (now - lastNotifyMs >= 1000) {
      lastNotifyMs = now;
      refreshValues();
      if (statusCharacteristic && clientConnected) statusCharacteristic->notify();
    }
    if (!clientConnected && reason == "app_command" && now - startedAtMs > 10UL * 60UL * 1000UL) {
      stopAdvertising();
      return;
    }
    if (!clientConnected && now - startedAtMs > 10UL * 60UL * 1000UL) {
      sessionId = String((uint32_t)esp_random(), HEX);
      passkey = 100000 + (esp_random() % 900000);
      NimBLEDevice::setSecurityPasskey(passkey);
      startedAtMs = now;
      authenticated = false;
      refreshValues();
    }
  }

  void refreshValues() {
    if (!statusCharacteristic || !dataCharacteristic) return;
    String status = networkV2StatusJson();
    String data = networkV2DataJson();
    // Never truncate JSON into an invalid GATT payload. Detailed diagnostics
    // remain available over MQTT and the Setup Portal when a compact BLE
    // representation unexpectedly exceeds the characteristic budget.
    if (status.length() > 511) {
      status = "{\"v\":2,\"phase\":\"payload_error\",\"error\":\"ble_status_too_large\"}";
    }
    if (data.length() > 511) {
      data = "{\"v\":2,\"ok\":false,\"error\":\"ble_data_too_large\"}";
    }
    statusCharacteristic->setValue((uint8_t*)status.c_str(), status.length());
    dataCharacteristic->setValue((uint8_t*)data.c_str(), data.length());
  }

private:
  class ServerCallbacks : public NimBLEServerCallbacks {
  public:
    explicit ServerCallbacks(BLEProvisioningTransport* owner) : owner(owner) {}
    void onConnect(NimBLEServer*) override {
      owner->clientConnected = true;
      owner->startedAtMs = millis();
    }
    void onDisconnect(NimBLEServer*) override {
      owner->clientConnected = false;
      owner->authenticated = false;
      owner->startedAtMs = millis();
      if (owner->active) NimBLEDevice::startAdvertising();
    }
    uint32_t onPassKeyRequest() override {
      owner->displayPairingCode();
      return owner->passkey;
    }
    void onAuthenticationComplete(ble_gap_conn_desc* desc) override {
      owner->authenticated = desc->sec_state.encrypted && desc->sec_state.authenticated;
      if (!owner->authenticated) NimBLEDevice::getServer()->disconnect(desc->conn_handle);
      owner->refreshValues();
    }
  private:
    BLEProvisioningTransport* owner;
  };

  class StatusCallbacks : public NimBLECharacteristicCallbacks {
  public:
    explicit StatusCallbacks(BLEProvisioningTransport* owner) : owner(owner) {}
    void onRead(NimBLECharacteristic*) override { owner->refreshValues(); }
  private:
    BLEProvisioningTransport* owner;
  };

  class CommandCallbacks : public NimBLECharacteristicCallbacks {
  public:
    explicit CommandCallbacks(BLEProvisioningTransport* owner) : owner(owner) {}
    void onWrite(NimBLECharacteristic* characteristic) override {
      if (!owner->authenticated) return;
      std::string raw = characteristic->getValue();
      owner->consumeFragment((const uint8_t*)raw.data(), raw.length());
    }
  private:
    BLEProvisioningTransport* owner;
  };

  DisplayEngine* display = nullptr;
  NimBLEServer* server = nullptr;
  NimBLECharacteristic* statusCharacteristic = nullptr;
  NimBLECharacteristic* dataCharacteristic = nullptr;
  NimBLECharacteristic* commandCharacteristic = nullptr;
  ServerCallbacks* serverCallbacks = nullptr;
  StatusCallbacks* statusCallbacks = nullptr;
  CommandCallbacks* commandCallbacks = nullptr;
  bool initialized = false;
  uint8_t commandBuffer[768];
  size_t expectedLength = 0;
  size_t receivedLength = 0;
  unsigned long lastNotifyMs = 0;
  unsigned long stopAtMs = 0;

  void consumeFragment(const uint8_t* data, size_t length) {
    if (!data || length == 0) return;
    uint8_t opcode = data[0];
    if (opcode == 0x01 && length >= 3) {
      expectedLength = (size_t)data[1] | ((size_t)data[2] << 8);
      receivedLength = 0;
      if (expectedLength == 0 || expectedLength > sizeof(commandBuffer)) expectedLength = 0;
      return;
    }
    if (opcode == 0x02 && length >= 3 && expectedLength > 0) {
      size_t offset = (size_t)data[1] | ((size_t)data[2] << 8);
      size_t chunk = length - 3;
      if (offset + chunk > expectedLength || offset + chunk > sizeof(commandBuffer)) return;
      memcpy(commandBuffer + offset, data + 3, chunk);
      receivedLength = max(receivedLength, offset + chunk);
      return;
    }
    if (opcode == 0x03 && expectedLength > 0 && receivedLength == expectedLength) {
      DynamicJsonDocument doc(1024);
      DeserializationError parseError = deserializeJson(doc, commandBuffer, expectedLength);
      String error;
      if (parseError) error = "invalid_command_json";
      else if (!networkV2ApplyProvisioningCommand(doc, error) && !error.length()) error = "command_rejected";
      expectedLength = 0;
      receivedLength = 0;
      refreshValues();
      if (statusCharacteristic && clientConnected) statusCharacteristic->notify();
    }
  }

  void displayPairingCode() {
    if (!display) return;
    char code[7];
    snprintf(code, sizeof(code), "%06u", (unsigned int)passkey);
    display->setScreen(true);
    display->drawText("BLE PAIR", code, "Mac App", "10 min");
  }
};
