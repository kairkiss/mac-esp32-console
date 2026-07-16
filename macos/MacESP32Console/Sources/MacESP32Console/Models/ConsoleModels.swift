import AppKit
import Foundation

enum ConsoleSection: String, CaseIterable, Identifiable {
    case home
    case screen
    case deepseek
    case performance
    case automation
    case device
    case diagnostics

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "首页"
        case .screen: return "屏幕显示"
        case .deepseek: return "DeepSeek 对话"
        case .performance: return "Mac 状态"
        case .automation: return "自动场景"
        case .device: return "设备与配网"
        case .diagnostics: return "诊断与向导"
        }
    }

    var subtitle: String {
        switch self {
        case .home: return "桌面机器人总览"
        case .screen: return "输入文字并显示到 OLED"
        case .deepseek: return "短句回复，流式上屏"
        case .performance: return "CPU、内存、温度、存储"
        case .automation: return "上下文触发 OLED 场景"
        case .device: return "唤醒、重启、Wi-Fi/MQTT"
        case .diagnostics: return "系统检查、首次配置"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "robot"
        case .screen: return "display"
        case .deepseek: return "sparkles"
        case .performance: return "gauge.with.dots.needle.67percent"
        case .automation: return "wand.and.stars"
        case .device: return "wifi.router"
        case .diagnostics: return "stethoscope"
        }
    }
}

enum DisplayQueueSource: String, Codable {
    case console
    case deepseek
    case telegram
    case performance
    case shortcuts

    var label: String {
        switch self {
        case .console: return "屏幕"
        case .deepseek: return "DeepSeek"
        case .telegram: return "Telegram"
        case .performance: return "Mac 状态"
        case .shortcuts: return "Shortcuts"
        }
    }
}

enum CompanionTimelineFilter: String, CaseIterable, Identifiable {
    case all
    case automation
    case device
    case network
    case telegram
    case shortcuts
    case ota
    case permission
    case error

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "全部"
        case .automation: return "自动"
        case .device: return "设备"
        case .network: return "网络"
        case .telegram: return "Telegram"
        case .shortcuts: return "Shortcuts"
        case .ota: return "OTA"
        case .permission: return "权限"
        case .error: return "错误"
        }
    }
}

enum AppLogCategory: String, Codable, CaseIterable, Identifiable {
    case app
    case companion
    case display
    case device
    case network
    case telegram
    case shortcuts
    case ota
    case permission
    case diagnostics

    var id: String { rawValue }

    var label: String {
        switch self {
        case .app: return "App"
        case .companion: return "Companion"
        case .display: return "Display"
        case .device: return "Device"
        case .network: return "Network"
        case .telegram: return "Telegram"
        case .shortcuts: return "Shortcuts"
        case .ota: return "OTA"
        case .permission: return "Permission"
        case .diagnostics: return "Diagnostics"
        }
    }
}

enum AppLogLevel: String, Codable, CaseIterable {
    case info
    case success
    case warning
    case error
}

struct AppLogEntry: Identifiable, Codable {
    var id = UUID()
    var date = Date()
    var category: AppLogCategory
    var level: AppLogLevel
    var title: String
    var detail: String
    var source: String
    var mode: String?
    var scene: String?
    var action: String?

    var line: String {
        let time = date.formatted(date: .omitted, time: .standard)
        let extra = detail.isEmpty ? "" : " - \(detail)"
        return "[\(time)] [\(category.label)] [\(level.rawValue.uppercased())] \(title)\(extra)"
    }

    var dictionary: [String: Any] {
        [
            "time": ISO8601DateFormatter().string(from: date),
            "category": category.rawValue,
            "level": level.rawValue,
            "title": AppLogEntry.redact(title),
            "detail": AppLogEntry.redact(detail),
            "source": AppLogEntry.redact(source),
            "mode": mode.map(AppLogEntry.redact) ?? NSNull(),
            "scene": scene.map(AppLogEntry.redact) ?? NSNull(),
            "action": action.map(AppLogEntry.redact) ?? NSNull()
        ]
    }

    static func redact(_ value: String) -> String {
        var output = value
        let patterns = [
            #"(?i)(telegram|bot|deepseek|api|ota|authorization|password|pass|token|key)([_ -]?(token|key|pass|password)?)?\s*[:=]\s*[^,\s]+"#,
            #"(?i)(Bearer\s+)[A-Za-z0-9._\-]+"#,
            #"(?i)(sk-[A-Za-z0-9_\-]{8,})"#,
            #"\b\d{8,}:[A-Za-z0-9_\-]{16,}\b"#
        ]
        for pattern in patterns {
            output = output.replacingOccurrences(of: pattern, with: "[REDACTED]", options: .regularExpression)
        }
        return output
    }
}

struct DisplayQueueItem: Identifiable {
    let id = UUID()
    var text: String
    var style: ConsoleStyle
    var durationMs: Int
    var source: DisplayQueueSource
    var createdAt = Date()

    var preview: String {
        text.replacingOccurrences(of: "\n", with: " ").prefixText(30)
    }
}

enum ConsoleStyle: String, CaseIterable, Identifiable {
    case full
    case bubble
    case caption

    var id: String { rawValue }
}

struct DeviceStatusSnapshot {
    var online = false
    var petState: [String: String] = [:]
    var macState: [String: String] = [:]
    var updatedAt = Date.distantPast

    var firmware: String { petState["fw_version"] ?? petState["fw"] ?? "--" }
    var ip: String { petState["ip"] ?? "--" }
    var rssi: String { petState["rssi"] ?? "--" }
    var mqttHost: String { petState["mqtt_host"] ?? "--" }
    var mqttConnected: String { petState["mqtt_connected"] ?? "--" }
    var uptimeMs: String { petState["uptime_ms"] ?? "--" }
    var heap: String { petState["heap"] ?? petState["free_heap"] ?? "--" }
    var configPortal: String { petState["config_portal"] ?? "--" }
    var configPortalReason: String { petState["config_portal_reason"] ?? "--" }
    var configPortalAgeMs: String { petState["config_portal_age_ms"] ?? "0" }
    var configPortalTimeoutMs: String { petState["config_portal_timeout_ms"] ?? "0" }
    var configPortalRemainingMs: String { petState["config_portal_remaining_ms"] ?? "0" }
    var configPortalAgeLabel: String { Self.formatMs(configPortalAgeMs) }
    var configPortalTimeoutLabel: String { Self.formatMs(configPortalTimeoutMs) }
    var configPortalRemainingLabel: String { Self.formatMs(configPortalRemainingMs) }
    var onboardingState: String { petState["onboarding_state"] ?? "--" }
    var candidateSSID: String { petState["candidate_ssid"] ?? "--" }
    var candidatePending: String { petState["candidate_pending"] ?? "--" }
    var wifiSSID: String { petState["wifi_ssid"] ?? "--" }
    var wifiConnectState: String { petState["wifi_connect_state"] ?? "--" }
    var lastWiFiError: String { petState["last_wifi_error"] ?? "--" }
    var mqttVerificationState: String { petState["mqtt_verification_state"] ?? "--" }
    var configApplyResult: String { petState["config_apply_result"] ?? "--" }
    var fallbackReason: String { petState["fallback_reason"] ?? "--" }
    var lastSuccessfulNetworkTransition: String { petState["last_successful_network_transition"] ?? "--" }
    var wifiProfileCount: String { petState["wifi_profile_count"] ?? "--" }
    var wifiProfileID: String { petState["wifi_profile_id"] ?? "--" }
    var wifiProfileSelectionReason: String { petState["wifi_profile_selection_reason"] ?? "--" }
    var candidateResult: String { petState["candidate_result"] ?? "--" }
    var candidateError: String { petState["candidate_error"] ?? "--" }
    var networkV2Phase: String { petState["network_v2_phase"] ?? onboardingState }
    var brokerDiscoveryMethod: String { petState["broker_discovery_method"] ?? "--" }
    var brokerInstance: String { petState["broker_instance"] ?? "--" }
    var brokerAddress: String { petState["broker_address"] ?? "--" }
    var bleProvisioning: String { petState["ble_provisioning"] ?? "--" }
    var screenOffReason: String { petState["screen_off_reason"] ?? "--" }
    var lastMacStateAgeMs: String { petState["last_mac_state_age_ms"] ?? "--" }
    var tempSeen: String { petState["temp_c_seen"] ?? "--" }
    var networkReason: String { petState["network_reason"] ?? "--" }
    var macLink: String {
        if let value = petState["mac_link"] { return value }
        if let ageText = petState["last_mac_state_age_ms"], let age = Int(ageText) {
            return age < 10_000 ? "ok" : "stale"
        }
        return "--"
    }
    var mood: String { petState["current_mood"] ?? petState["mood"] ?? "--" }
    var scene: String { petState["current_scene"] ?? petState["scene"] ?? "--" }
    var screenOn: String { petState["screen_on"] ?? "--" }
    var fanPct: String { petState["fan_pct"] ?? "--" }
    var reason: String { petState["mood_reason"] ?? "--" }
    var macLocked: Bool {
        let raw = (macState["locked"] ?? "").lowercased()
        return raw == "true" || raw == "1" || raw == "yes"
    }
    var lockState: String { macLocked ? "locked" : "unlocked" }
    var companionMode: String { petState["companion_mode"] ?? "--" }
    var expressionMood: String { petState["expression_mood"] ?? "--" }
    var expressionEnergy: String { petState["expression_energy"] ?? "--" }
    var expressionAttention: String { petState["expression_attention"] ?? "--" }
    var expressionStress: String { petState["expression_stress"] ?? "--" }
    var expressionAccessory: String { petState["expression_accessory"] ?? "--" }
    var expressionMotion: String { petState["expression_motion"] ?? "--" }
    var expressionReason: String { petState["expression_reason"] ?? "--" }
    var expressionAgeMs: String { petState["expression_age_ms"] ?? "--" }
    var expressionTtlMs: String { petState["expression_ttl_ms"] ?? "--" }
    var expressionTtlRemainingMs: String { petState["expression_ttl_remaining_ms"] ?? "--" }
    var expressionSource: String { petState["expression_source"] ?? "--" }
    var expressionExpired: String { petState["expression_expired"] ?? "--" }
    var expressionPriority: String { petState["expression_priority"] ?? petState["priority"] ?? "--" }
    var expressionTransition: String { petState["expression_transition"] ?? "--" }
    var expressionLastClearReason: String { petState["expression_last_clear_reason"] ?? "--" }
    var expressionPersonality: String { petState["expression_personality"] ?? "--" }
    var expressionTtlRemainingLabel: String { Self.formatMs(expressionTtlRemainingMs) }
    var displaySource: String { petState["display_source"] ?? "--" }
    var lastDisplaySource: String { petState["last_display_source"] ?? displaySource }
    var lastCommandSource: String { petState["last_command_source"] ?? "--" }
    var lastManualActionAgeMs: String { petState["last_manual_action_age_ms"] ?? "--" }

    private static func formatMs(_ text: String) -> String {
        guard let ms = Int(text) else { return text }
        if ms >= 60_000 { return "\(ms / 60_000)m \((ms % 60_000) / 1000)s" }
        return "\(ms / 1000)s"
    }
}

struct OTAStatusSnapshot: Decodable {
    var ok: Bool
    var fw: String
    var fwVersion: String
    var freeHeap: Int
    var sketchSize: Int
    var freeSketchSpace: Int
    var otaSupported: Bool
    var tokenRequired: Bool
    var securityLevel: String
    var lastOTAResult: String
    var lastOTAError: String
    var reason: String

    enum CodingKeys: String, CodingKey {
        case ok, fw, reason
        case fwVersion = "fw_version"
        case freeHeap = "free_heap"
        case sketchSize = "sketch_size"
        case freeSketchSpace = "free_sketch_space"
        case otaSupported = "ota_supported"
        case tokenRequired = "token_required"
        case securityLevel = "security_level"
        case lastOTAResult = "last_ota_result"
        case lastOTAError = "last_ota_error"
    }

    init(
        ok: Bool,
        fw: String,
        fwVersion: String,
        freeHeap: Int,
        sketchSize: Int,
        freeSketchSpace: Int,
        otaSupported: Bool,
        tokenRequired: Bool,
        securityLevel: String,
        lastOTAResult: String,
        lastOTAError: String,
        reason: String
    ) {
        self.ok = ok
        self.fw = fw
        self.fwVersion = fwVersion
        self.freeHeap = freeHeap
        self.sketchSize = sketchSize
        self.freeSketchSpace = freeSketchSpace
        self.otaSupported = otaSupported
        self.tokenRequired = tokenRequired
        self.securityLevel = securityLevel
        self.lastOTAResult = lastOTAResult
        self.lastOTAError = lastOTAError
        self.reason = reason
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        ok = try container.decodeIfPresent(Bool.self, forKey: .ok) ?? false
        fw = try container.decodeIfPresent(String.self, forKey: .fw) ?? "--"
        fwVersion = try container.decodeIfPresent(String.self, forKey: .fwVersion) ?? fw
        freeHeap = try container.decodeIfPresent(Int.self, forKey: .freeHeap) ?? 0
        sketchSize = try container.decodeIfPresent(Int.self, forKey: .sketchSize) ?? 0
        freeSketchSpace = try container.decodeIfPresent(Int.self, forKey: .freeSketchSpace) ?? 0
        otaSupported = try container.decodeIfPresent(Bool.self, forKey: .otaSupported) ?? false
        tokenRequired = try container.decodeIfPresent(Bool.self, forKey: .tokenRequired) ?? false
        securityLevel = try container.decodeIfPresent(String.self, forKey: .securityLevel) ?? "unknown"
        lastOTAResult = try container.decodeIfPresent(String.self, forKey: .lastOTAResult) ?? "none"
        lastOTAError = try container.decodeIfPresent(String.self, forKey: .lastOTAError) ?? ""
        reason = try container.decodeIfPresent(String.self, forKey: .reason) ?? "not_checked"
    }

    static let empty = OTAStatusSnapshot(ok: false, fw: "--", fwVersion: "--", freeHeap: 0, sketchSize: 0, freeSketchSpace: 0, otaSupported: false, tokenRequired: false, securityLevel: "not_checked", lastOTAResult: "none", lastOTAError: "", reason: "not_checked")
}

struct OLEDBitmap {
    let id: String
    let bytes: [UInt8]
    let previewImage: NSImage

    var base64: String {
        Data(bytes).base64EncodedString()
    }
}

struct BitmapCommand: Encodable {
    let v: Int
    let id: String
    let w: Int
    let h: Int
    let format: String
    let encoding: String
    let durationMs: Int
    let data: String

    enum CodingKeys: String, CodingKey {
        case v, id, w, h, format, encoding, data
        case durationMs = "duration_ms"
    }
}

struct BitmapPageCommand: Encodable {
    let v: Int
    let id: String
    let pageIndex: Int
    let pageCount: Int
    let w: Int
    let h: Int
    let format: String
    let encoding: String
    let durationMs: Int
    let source: String
    let data: String

    enum CodingKeys: String, CodingKey {
        case v, id, w, h, format, encoding, source, data
        case pageIndex = "page_index"
        case pageCount = "page_count"
        case durationMs = "duration_ms"
    }
}

struct SceneCommand: Encodable {
    let v: Int
    let scene: String
    let durationMs: Int
    let source: String

    enum CodingKeys: String, CodingKey {
        case v, scene, source
        case durationMs = "duration_ms"
    }
}

struct DeviceCommand: Encodable {
    let v: Int
    let action: String
    var timeoutMs: Int? = nil
    var mode: String? = nil
    var mood: String? = nil
    var energy: Int? = nil
    var attention: Int? = nil
    var stress: Int? = nil
    var accessory: String? = nil
    var motion: String? = nil
    var reason: String? = nil
    var ttlMs: Int? = nil
    var priority: Int? = nil
    var source: String? = nil

    enum CodingKeys: String, CodingKey {
        case v, action, mode, mood, energy, attention, stress, accessory, motion, reason, priority, source
        case timeoutMs = "timeout_ms"
        case ttlMs = "ttl_ms"
    }
}

struct ShortcutCommand: Decodable {
    var action: String
    var scene: String?
    var mode: String?
    var text: String?
    var source: String?
}

struct OTAConfigCommand: Encodable {
    let v: Int
    let action: String
    let token: String
}

struct NetworkConfigCommand: Encodable {
    let v: Int
    let ssid: String
    let password: String
    let mqttHost: String
    let mqttPort: Int
    let openNetwork: Bool
    let requestID: String

    init(v: Int = 1, ssid: String, password: String, mqttHost: String, mqttPort: Int, openNetwork: Bool = false, requestID: String = UUID().uuidString) {
        self.v = v
        self.ssid = ssid
        self.password = password
        self.mqttHost = mqttHost
        self.mqttPort = mqttPort
        self.openNetwork = openNetwork
        self.requestID = requestID
    }

    enum CodingKeys: String, CodingKey {
        case v, ssid, password
        case mqttHost = "mqtt_host"
        case mqttPort = "mqtt_port"
        case openNetwork = "open_network"
        case requestID = "config_request_id"
    }
}

struct ChatMessage: Identifiable {
    enum Role: Equatable {
        case user
        case assistant
        case system
    }

    let id = UUID()
    var role: Role
    var text: String
}

struct MacPerformanceSnapshot {
    var cpuPct: Int = 0
    var memPct: Int = 0
    var memoryUsedGB: Double = 0
    var memoryTotalGB: Double = 0
    var tempC: Int?
    var thermalSource: String = "unavailable"
    var storageUsedGB: Double = 0
    var storageTotalGB: Double = 0
    var app: String = "Unknown"
    var idleS: Int = 0
    var time: String = "--:--"
    var updatedAt = Date()
}

struct TelegramLogEntry: Identifiable {
    let id = UUID()
    var text: String
    var date = Date()
}

enum DiagnosticStatus: String {
    case pass
    case warn
    case fail
    case checking

    var label: String {
        switch self {
        case .pass: return "PASS"
        case .warn: return "WARN"
        case .fail: return "FAIL"
        case .checking: return "CHECK"
        }
    }
}

struct DiagnosticItem: Identifiable {
    let id = UUID()
    var title: String
    var status: DiagnosticStatus
    var detail: String
    var fix: String
}

struct DiagnosticReport {
    var items: [DiagnosticItem] = []
    var macIPs: [String] = []
    var updatedAt = Date.distantPast

    var hasFailure: Bool {
        items.contains { $0.status == .fail }
    }

    var summary: String {
        let passCount = items.filter { $0.status == .pass }.count
        let warnCount = items.filter { $0.status == .warn }.count
        let failCount = items.filter { $0.status == .fail }.count
        return "\(passCount) pass / \(warnCount) warn / \(failCount) fail"
    }
}

private extension StringProtocol {
    func prefixText(_ length: Int) -> String {
        let result = String(prefix(length))
        return count > length ? result + "..." : result
    }
}
