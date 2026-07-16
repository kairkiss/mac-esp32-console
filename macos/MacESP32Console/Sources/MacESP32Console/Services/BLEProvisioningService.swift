import CoreBluetooth
import Foundation

@MainActor
final class BLEProvisioningService: NSObject, ObservableObject {
    static let serviceUUID = CBUUID(string: "3F6A0001-4F31-4D43-4553-503332000001")
    private static let statusUUID = CBUUID(string: "3F6A0002-4F31-4D43-4553-503332000001")
    private static let dataUUID = CBUUID(string: "3F6A0003-4F31-4D43-4553-503332000001")
    private static let commandUUID = CBUUID(string: "3F6A0004-4F31-4D43-4553-503332000001")

    @Published private(set) var state: BLEProvisioningConnectionState = .idle
    @Published private(set) var devices: [BLEProvisioningDevice] = []
    @Published private(set) var connectedDeviceName = "--"
    @Published private(set) var status: BLEProvisioningStatus?
    @Published private(set) var profiles: [BLEWiFiProfile] = []
    @Published private(set) var networks: [NearbyWiFiNetwork] = []
    @Published private(set) var lastError = ""

    var eventHandler: ((String, String, Bool) -> Void)?

    private var central: CBCentralManager?
    private var discoveryRequested = false
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var peripheral: CBPeripheral?
    private var statusCharacteristic: CBCharacteristic?
    private var dataCharacteristic: CBCharacteristic?
    private var commandCharacteristic: CBCharacteristic?
    private var writeContinuation: CheckedContinuation<Void, Error>?

    override init() {
        super.init()
    }

    func startDiscovery() {
        lastError = ""
        devices = []
        discoveryRequested = true
        if central == nil {
            // Delay the macOS Bluetooth permission request until the user
            // explicitly starts Network V2 provisioning.
            central = CBCentralManager(delegate: self, queue: .main)
            state = .scanning
            return
        }
        guard central?.state == .poweredOn else {
            state = .bluetoothUnavailable
            lastError = bluetoothStateMessage
            return
        }
        beginScan()
    }

    private func beginScan() {
        guard let central, central.state == .poweredOn else { return }
        state = .scanning
        central.scanForPeripherals(withServices: [Self.serviceUUID], options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        eventHandler?("开始 BLE 配网", "Mac 保持当前 Wi-Fi，正在查找 MacESP32 设备。", true)
    }

    func connect(to id: UUID) {
        guard let central, let target = peripherals[id] else { return }
        central.stopScan()
        peripheral = target
        target.delegate = self
        state = .connecting
        central.connect(target, options: nil)
    }

    func disconnect() {
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
        central?.stopScan()
        discoveryRequested = false
        resetConnection(state: .idle)
    }

    func requestScan() async throws {
        try await sendCommand(["v": 2, "action": "scan"])
        state = .verifying
        eventHandler?("扫描附近 Wi-Fi", "扫描由 ESP32 执行，Mac 不会离开当前网络。", true)
    }

    func requestProfiles() async throws {
        try await sendCommand(["v": 2, "action": "list_profiles"])
        readCurrentValues()
    }

    func submitProfile(ssid: String, password: String, open: Bool, priority: Int,
                       brokerHostname: String, profileID: String? = nil) async throws {
        var command: [String: Any] = [
            "v": 2,
            "action": profileID == nil ? "add_profile" : "update_profile",
            "ssid": ssid,
            "password": open ? "" : password,
            "open": open,
            "priority": priority,
            "broker_hostname": brokerHostname,
            "source": "mac_app_ble"
        ]
        if let profileID { command["profile_id"] = profileID }
        state = .submitting
        try await sendCommand(command)
        state = .verifying
        eventHandler?("候选网络已安全写入", "设备正在验证 \(ssid)。密码未写入日志。", true)
    }

    func deleteProfile(_ id: String) async throws {
        try await sendCommand(["v": 2, "action": "delete_profile", "profile_id": id])
        try await requestProfiles()
    }

    func setProfile(_ id: String, enabled: Bool) async throws {
        try await sendCommand(["v": 2, "action": "set_enabled", "profile_id": id, "enabled": enabled])
        try await requestProfiles()
    }

    func setProfilePriority(_ id: String, priority: Int) async throws {
        try await sendCommand(["v": 2, "action": "set_priority", "profile_id": id, "priority": min(100, max(0, priority))])
        try await requestProfiles()
    }

    func cancelCandidate() async throws {
        try await sendCommand(["v": 2, "action": "cancel"])
    }

    private func sendCommand(_ object: [String: Any]) async throws {
        guard let peripheral, commandCharacteristic != nil else {
            throw BLEProvisioningError.notReady
        }
        let payload = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
        guard payload.count <= 768 else { throw BLEProvisioningError.commandTooLarge }
        let maxChunk = max(20, min(180, peripheral.maximumWriteValueLength(for: .withResponse) - 3))
        try await writePacket(Data([0x01, UInt8(payload.count & 0xff), UInt8((payload.count >> 8) & 0xff)]))
        var offset = 0
        while offset < payload.count {
            let end = min(payload.count, offset + maxChunk)
            var packet = Data([0x02, UInt8(offset & 0xff), UInt8((offset >> 8) & 0xff)])
            packet.append(payload[offset..<end])
            try await writePacket(packet)
            offset = end
        }
        try await writePacket(Data([0x03]))
        readCurrentValues()
    }

    private func writePacket(_ packet: Data) async throws {
        guard let peripheral, let commandCharacteristic else { throw BLEProvisioningError.notReady }
        try await withCheckedThrowingContinuation { continuation in
            writeContinuation = continuation
            peripheral.writeValue(packet, for: commandCharacteristic, type: .withResponse)
        }
    }

    private func readCurrentValues() {
        if let statusCharacteristic { peripheral?.readValue(for: statusCharacteristic) }
        if let dataCharacteristic { peripheral?.readValue(for: dataCharacteristic) }
    }

    private func decodeStatus(_ data: Data) {
        do {
            let next = try JSONDecoder().decode(BLEProvisioningStatus.self, from: data)
            status = next
            if next.isStrictlyComplete {
                state = .completed
                eventHandler?("网络迁移完成", "\(next.currentSSID) · \(next.wifiIP) · \(next.brokerMethod)", true)
            } else if next.candidatePending || ["candidate_verifying", "dhcp_waiting", "dhcp_ready", "mqtt_waiting", "maclink_waiting"].contains(next.phase) {
                state = .verifying
            }
            if next.dataKind == "networks" || next.dataKind == "profiles" {
                if let dataCharacteristic { peripheral?.readValue(for: dataCharacteristic) }
            }
        } catch {
            report(error, title: "无法读取 BLE 设备状态")
        }
    }

    private func decodeData(_ data: Data) {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        if let list = object["p"] as? [[Any]] {
            profiles = list.compactMap { raw in
                guard raw.count >= 6, let id = raw[0] as? String, let ssid = raw[1] as? String else { return nil }
                return BLEWiFiProfile(
                    id: id,
                    ssid: ssid,
                    open: raw[2] as? Bool ?? false,
                    enabled: raw[3] as? Bool ?? true,
                    priority: raw[4] as? Int ?? 50,
                    active: raw[5] as? Bool ?? false
                )
            }
        } else if let list = (object["n"] ?? object["networks"]) as? [[String: Any]] {
            networks = list.compactMap { raw in
                guard let ssid = (raw["s"] ?? raw["ssid"]) as? String,
                      let rssi = (raw["r"] ?? raw["rssi"]) as? Int else { return nil }
                return NearbyWiFiNetwork(
                    ssid: ssid,
                    rssi: rssi,
                    secure: (raw["q"] ?? raw["secure"]) as? Bool ?? true
                )
            }.sorted { $0.rssi > $1.rssi }
        }
    }

    private func report(_ error: Error, title: String) {
        lastError = error.localizedDescription
        state = .failed
        eventHandler?(title, error.localizedDescription, false)
    }

    private func resetConnection(state nextState: BLEProvisioningConnectionState) {
        peripheral = nil
        statusCharacteristic = nil
        dataCharacteristic = nil
        commandCharacteristic = nil
        connectedDeviceName = "--"
        state = nextState
    }

    private var bluetoothStateMessage: String {
        switch central?.state {
        case .unauthorized: return "请在系统设置中允许 App 使用蓝牙。"
        case .poweredOff: return "请先打开 Mac 蓝牙。"
        case .unsupported: return "这台 Mac 不支持 BLE 配网。"
        default: return "蓝牙尚未准备好。"
        }
    }
}

extension BLEProvisioningService: @preconcurrency CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            if discoveryRequested { beginScan() }
            else if state == .bluetoothUnavailable { state = .idle }
            return
        }
        if central.state != .unknown && central.state != .resetting && state != .idle {
            state = .bluetoothUnavailable
            lastError = bluetoothStateMessage
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        peripherals[peripheral.identifier] = peripheral
        let name = peripheral.name ?? advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? "MacESP32"
        let item = BLEProvisioningDevice(id: peripheral.identifier, name: name, rssi: RSSI.intValue)
        if let index = devices.firstIndex(where: { $0.id == item.id }) { devices[index] = item }
        else { devices.append(item) }
        devices.sort { $0.rssi > $1.rssi }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        connectedDeviceName = peripheral.name ?? "MacESP32"
        state = .discovering
        peripheral.discoverServices([Self.serviceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        report(error ?? BLEProvisioningError.connectionFailed, title: "BLE 连接失败")
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        if let error { report(error, title: "BLE 已断开") }
        else { resetConnection(state: .idle) }
    }
}

extension BLEProvisioningService: @preconcurrency CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error { report(error, title: "无法读取 BLE 服务"); return }
        guard let service = peripheral.services?.first(where: { $0.uuid == Self.serviceUUID }) else {
            report(BLEProvisioningError.serviceMissing, title: "设备不支持 Network V2")
            return
        }
        peripheral.discoverCharacteristics([Self.statusUUID, Self.dataUUID, Self.commandUUID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        if let error { report(error, title: "无法建立 BLE 配网通道"); return }
        for characteristic in service.characteristics ?? [] {
            switch characteristic.uuid {
            case Self.statusUUID: statusCharacteristic = characteristic
            case Self.dataUUID: dataCharacteristic = characteristic
            case Self.commandUUID: commandCharacteristic = characteristic
            default: break
            }
        }
        guard statusCharacteristic != nil, dataCharacteristic != nil, commandCharacteristic != nil else {
            report(BLEProvisioningError.characteristicMissing, title: "BLE 配网通道不完整")
            return
        }
        if let statusCharacteristic { peripheral.setNotifyValue(true, for: statusCharacteristic) }
        state = .ready
        readCurrentValues()
        eventHandler?("BLE 安全通道已连接", "写入密码时 macOS 会要求输入 OLED 上的六位配对码。", true)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error { report(error, title: "BLE 状态读取失败"); return }
        guard let data = characteristic.value else { return }
        if characteristic.uuid == Self.statusUUID { decodeStatus(data) }
        else if characteristic.uuid == Self.dataUUID { decodeData(data) }
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let continuation = writeContinuation else { return }
        writeContinuation = nil
        if let error { continuation.resume(throwing: error) }
        else { continuation.resume() }
    }
}

enum BLEProvisioningError: LocalizedError {
    case notReady
    case commandTooLarge
    case connectionFailed
    case serviceMissing
    case characteristicMissing

    var errorDescription: String? {
        switch self {
        case .notReady: return "请先连接 ESP32 的 BLE 配网通道。"
        case .commandTooLarge: return "配网命令过大。"
        case .connectionFailed: return "无法连接 ESP32 蓝牙。"
        case .serviceMissing: return "设备固件尚未提供 Network V2 BLE 服务。"
        case .characteristicMissing: return "设备 BLE 配网通道不完整。"
        }
    }
}
