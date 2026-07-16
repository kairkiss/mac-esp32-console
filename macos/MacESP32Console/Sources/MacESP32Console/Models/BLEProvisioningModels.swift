import Foundation

enum BLEProvisioningConnectionState: String {
    case idle
    case bluetoothUnavailable
    case scanning
    case connecting
    case discovering
    case ready
    case submitting
    case verifying
    case completed
    case failed

    var title: String {
        switch self {
        case .idle: return "等待开始"
        case .bluetoothUnavailable: return "蓝牙不可用"
        case .scanning: return "正在查找设备"
        case .connecting: return "正在连接设备"
        case .discovering: return "正在建立安全通道"
        case .ready: return "设备已连接"
        case .submitting: return "正在安全写入"
        case .verifying: return "设备正在验证网络"
        case .completed: return "网络连接完成"
        case .failed: return "操作未完成"
        }
    }
}

struct BLEProvisioningDevice: Identifiable, Hashable {
    let id: UUID
    let name: String
    let rssi: Int
}

struct BLEProvisioningStatus: Decodable {
    var version = 2
    var id = "desk1"
    var firmware = "--"
    var phase = "unknown"
    var transport = "ble"
    var sessionID = ""
    var bleConnected = false
    var bleAuthenticated = false
    var profileCount = 0
    var candidatePending = false
    var candidateSSID = ""
    var candidateResult = "none"
    var currentSSID = ""
    var wifiConnected = false
    var wifiIP = ""
    var brokerMethod = "none"
    var brokerInstance = ""
    var brokerAddress = ""
    var brokerPort = 1883
    var mqttConnected = false
    var macLink = "--"
    var dataKind = "profiles"
    var scanInProgress = false
    var error = ""

    enum CodingKeys: String, CodingKey {
        case version = "v"
        case id
        case firmware = "fw"
        case phase, transport
        case sessionID = "session_id"
        case bleConnected = "ble_connected"
        case bleAuthenticated = "ble_authenticated"
        case profileCount = "profile_count"
        case candidatePending = "candidate_pending"
        case candidateSSID = "candidate_ssid"
        case candidateResult = "candidate_result"
        case currentSSID = "current_ssid"
        case wifiConnected = "wifi_connected"
        case wifiIP = "wifi_ip"
        case brokerMethod = "broker_method"
        case brokerInstance = "broker_instance"
        case brokerAddress = "broker_address"
        case brokerPort = "broker_port"
        case mqttConnected = "mqtt_connected"
        case macLink = "mac_link"
        case dataKind = "data_kind"
        case scanInProgress = "scan_in_progress"
        case error
    }

    init() {}

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        version = try values.decodeIfPresent(Int.self, forKey: .version) ?? version
        id = try values.decodeIfPresent(String.self, forKey: .id) ?? id
        firmware = try values.decodeIfPresent(String.self, forKey: .firmware) ?? firmware
        phase = try values.decodeIfPresent(String.self, forKey: .phase) ?? phase
        transport = try values.decodeIfPresent(String.self, forKey: .transport) ?? transport
        sessionID = try values.decodeIfPresent(String.self, forKey: .sessionID) ?? sessionID
        bleConnected = try values.decodeIfPresent(Bool.self, forKey: .bleConnected) ?? bleConnected
        bleAuthenticated = try values.decodeIfPresent(Bool.self, forKey: .bleAuthenticated) ?? bleAuthenticated
        profileCount = try values.decodeIfPresent(Int.self, forKey: .profileCount) ?? profileCount
        candidatePending = try values.decodeIfPresent(Bool.self, forKey: .candidatePending) ?? candidatePending
        candidateSSID = try values.decodeIfPresent(String.self, forKey: .candidateSSID) ?? candidateSSID
        candidateResult = try values.decodeIfPresent(String.self, forKey: .candidateResult) ?? candidateResult
        currentSSID = try values.decodeIfPresent(String.self, forKey: .currentSSID) ?? currentSSID
        wifiConnected = try values.decodeIfPresent(Bool.self, forKey: .wifiConnected) ?? wifiConnected
        wifiIP = try values.decodeIfPresent(String.self, forKey: .wifiIP) ?? wifiIP
        brokerMethod = try values.decodeIfPresent(String.self, forKey: .brokerMethod) ?? brokerMethod
        brokerInstance = try values.decodeIfPresent(String.self, forKey: .brokerInstance) ?? brokerInstance
        brokerAddress = try values.decodeIfPresent(String.self, forKey: .brokerAddress) ?? brokerAddress
        brokerPort = try values.decodeIfPresent(Int.self, forKey: .brokerPort) ?? brokerPort
        mqttConnected = try values.decodeIfPresent(Bool.self, forKey: .mqttConnected) ?? mqttConnected
        macLink = try values.decodeIfPresent(String.self, forKey: .macLink) ?? macLink
        dataKind = try values.decodeIfPresent(String.self, forKey: .dataKind) ?? dataKind
        scanInProgress = try values.decodeIfPresent(Bool.self, forKey: .scanInProgress) ?? scanInProgress
        error = try values.decodeIfPresent(String.self, forKey: .error) ?? error
    }

    var isStrictlyComplete: Bool {
        phase == "completed" && wifiConnected && mqttConnected && macLink == "ok" &&
            !candidatePending && ["bonjour_service", "stable_hostname", "last_known_ip"].contains(brokerMethod)
    }

    var progressLabel: String {
        if isStrictlyComplete { return "Wi-Fi、MQTT 与 MacLink 已验证" }
        switch phase {
        case "candidate_verifying", "connecting_profile": return "正在连接 Wi-Fi"
        case "dhcp_waiting": return "正在等待网络地址"
        case "dhcp_ready", "discovering_broker": return "正在通过 Bonjour 查找 Mac"
        case "mqtt_waiting": return "已找到 Mac，正在连接 MQTT"
        case "maclink_waiting": return "MQTT 已连接，正在等待 Mac 状态"
        case "all_profiles_failed", "ble_provisioning": return "等待新的网络配置"
        default: return error.isEmpty ? phase : "\(phase)：\(error)"
        }
    }
}

struct BLEWiFiProfile: Identifiable, Hashable {
    let id: String
    let ssid: String
    let open: Bool
    let enabled: Bool
    let priority: Int
    let active: Bool
}
