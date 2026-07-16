import Foundation

enum NetworkOnboardingPhase: String, Codable, CaseIterable {
    case idle
    case detecting
    case deviceOnline
    case portalRequired
    case joiningPortal
    case portalReady
    case scanning
    case submitting
    case restarting
    case verifyingWiFi
    case verifyingMQTT
    case completed
    case fallback
    case failed

    var title: String {
        switch self {
        case .idle: return "等待开始"
        case .detecting: return "正在检查网络"
        case .deviceOnline: return "设备在线，可直接换网"
        case .portalRequired: return "需要连接设备热点"
        case .joiningPortal: return "正在连接 MacESP32-Setup"
        case .portalReady: return "设备热点已连接"
        case .scanning: return "正在扫描附近 Wi-Fi"
        case .submitting: return "正在提交新配置"
        case .restarting: return "设备正在重启"
        case .verifyingWiFi: return "正在验证 Wi-Fi"
        case .verifyingMQTT: return "正在验证 Mac 连接"
        case .completed: return "换网完成"
        case .fallback: return "新配置失败，已保留恢复入口"
        case .failed: return "换网未完成"
        }
    }

    var isWorking: Bool {
        [.detecting, .joiningPortal, .scanning, .submitting, .restarting, .verifyingWiFi, .verifyingMQTT].contains(self)
    }
}

struct LocalIPv4Candidate: Identifiable, Hashable {
    let interface: String
    let address: String
    let priority: Int

    var id: String { "\(interface)-\(address)" }
    var label: String { "\(address)（\(interface)）" }
}

struct NearbyWiFiNetwork: Codable, Identifiable, Hashable {
    let ssid: String
    let rssi: Int
    let secure: Bool

    var id: String { ssid }
    var label: String { "\(ssid)  \(rssi) dBm\(secure ? "" : "  无密码")" }
}

struct SetupPortalStatus: Codable {
    var ok: Bool = false
    var fwVersion: String = "--"
    var onboardingState: String = "unknown"
    var portalActive: Bool = false
    var portalReason: String = ""
    var portalAgeMs: Int = 0
    var portalTimeoutMs: Int = 0
    var portalRemainingMs: Int = 0
    var setupAP: String = "MacESP32-Setup"
    var setupAPIP: String = "192.168.4.1"
    var setupAPClients: Int = 0
    var setupAPHTTPReachable: Bool = false
    var currentSSID: String = ""
    var candidateSSID: String = ""
    var candidatePending: Bool = false
    var wifiConnectState: String = "unknown"
    var wifiStatus: String = "unknown"
    var wifiConnected: Bool = false
    var wifiIP: String = ""
    var lastWiFiError: String = ""
    var mqttHost: String = ""
    var mqttPort: Int = 1883
    var mqttVerificationState: String = "unknown"
    var configApplyResult: String = "none"
    var fallbackReason: String = ""
    var lastSuccessfulNetworkTransition: String = ""

    enum CodingKeys: String, CodingKey {
        case ok
        case fwVersion = "fw_version"
        case onboardingState = "onboarding_state"
        case portalActive = "portal_active"
        case portalReason = "portal_reason"
        case portalAgeMs = "portal_age_ms"
        case portalTimeoutMs = "portal_timeout_ms"
        case portalRemainingMs = "portal_remaining_ms"
        case setupAP = "setup_ap"
        case setupAPIP = "setup_ap_ip"
        case setupAPClients = "setup_ap_clients"
        case setupAPHTTPReachable = "setup_ap_http_reachable"
        case currentSSID = "current_ssid"
        case candidateSSID = "candidate_ssid"
        case candidatePending = "candidate_pending"
        case wifiConnectState = "wifi_connect_state"
        case wifiStatus = "wifi_status"
        case wifiConnected = "wifi_connected"
        case wifiIP = "wifi_ip"
        case lastWiFiError = "last_wifi_error"
        case mqttHost = "mqtt_host"
        case mqttPort = "mqtt_port"
        case mqttVerificationState = "mqtt_verification_state"
        case configApplyResult = "config_apply_result"
        case fallbackReason = "fallback_reason"
        case lastSuccessfulNetworkTransition = "last_successful_network_transition"
    }

    var remainingLabel: String {
        guard portalTimeoutMs > 0 else { return portalActive ? "恢复模式，不自动关闭" : "--" }
        return "剩余 \(max(0, portalRemainingMs) / 1000) 秒"
    }

    var dictionary: [String: Any] {
        [
            "ok": ok,
            "fw_version": fwVersion,
            "onboarding_state": onboardingState,
            "portal_active": portalActive,
            "portal_reason": portalReason,
            "portal_age_ms": portalAgeMs,
            "portal_timeout_ms": portalTimeoutMs,
            "portal_remaining_ms": portalRemainingMs,
            "setup_ap": setupAP,
            "setup_ap_ip": setupAPIP,
            "setup_ap_clients": setupAPClients,
            "setup_ap_http_reachable": setupAPHTTPReachable,
            "current_ssid": currentSSID,
            "candidate_ssid": candidateSSID,
            "candidate_pending": candidatePending,
            "wifi_connect_state": wifiConnectState,
            "wifi_status": wifiStatus,
            "wifi_connected": wifiConnected,
            "wifi_ip": wifiIP,
            "last_wifi_error": lastWiFiError,
            "mqtt_host": mqttHost,
            "mqtt_port": mqttPort,
            "mqtt_verification_state": mqttVerificationState,
            "config_apply_result": configApplyResult,
            "fallback_reason": fallbackReason,
            "last_successful_network_transition": lastSuccessfulNetworkTransition
        ]
    }
}

struct NetworkTransitionEvent: Identifiable, Codable {
    let id: UUID
    let date: Date
    let phase: NetworkOnboardingPhase
    let title: String
    let detail: String
    let success: Bool

    init(phase: NetworkOnboardingPhase, title: String, detail: String, success: Bool = true) {
        id = UUID()
        date = Date()
        self.phase = phase
        self.title = title
        self.detail = detail
        self.success = success
    }

    var dictionary: [String: Any] {
        [
            "id": id.uuidString,
            "date": ISO8601DateFormatter().string(from: date),
            "phase": phase.rawValue,
            "title": title,
            "detail": AppLogEntry.redact(detail),
            "success": success
        ]
    }
}
