import Foundation

enum NetworkOnboardingError: LocalizedError {
    case invalidPortalURL
    case invalidResponse(String)
    case portalUnavailable
    case wifiInterfaceUnavailable
    case wifiJoinFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidPortalURL:
            return "配置热点地址无效。"
        case .invalidResponse(let detail):
            return detail.isEmpty ? "设备返回了无法识别的响应。" : detail
        case .portalUnavailable:
            return "尚未连接 MacESP32-Setup，无法访问设备配网页面。"
        case .wifiInterfaceUnavailable:
            return "没有找到 Mac 的 Wi-Fi 网卡。"
        case .wifiJoinFailed(let detail):
            return detail.isEmpty ? "Mac 无法连接目标 Wi-Fi。" : detail
        }
    }
}

struct NetworkOnboardingService {
    private let setupSSID = "MacESP32-Setup"
    private let setupPassword = "macesp32"

    func fetchPortalStatus(configURL: String) async throws -> SetupPortalStatus {
        let url = try endpoint(configURL, path: "status")
        var request = URLRequest(url: url)
        request.timeoutInterval = 4
        let (data, response) = try await portalSession.data(for: request)
        try validate(response: response, data: data)
        return try JSONDecoder().decode(SetupPortalStatus.self, from: data)
    }

    func scanNetworks(configURL: String) async throws -> [NearbyWiFiNetwork] {
        try await ensureSetupAPAssociation()
        let url = try endpoint(configURL, path: "scan")
        for _ in 0..<8 {
            var request = URLRequest(url: url)
            request.timeoutInterval = 5
            let (data, response) = try await portalSession.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw NetworkOnboardingError.invalidResponse("设备没有返回 HTTP 状态。")
            }
            if http.statusCode == 202 {
                try await Task.sleep(nanoseconds: 750_000_000)
                continue
            }
            try validate(response: response, data: data)
            let decoded = try JSONDecoder().decode(ScanResponse.self, from: data)
            return decoded.networks.sorted { lhs, rhs in lhs.rssi > rhs.rssi }
        }
        throw NetworkOnboardingError.invalidResponse("附近 Wi-Fi 扫描仍在进行，请稍后再试。")
    }

    func submitConfig(configURL: String, command: NetworkConfigCommand) async throws -> String {
        try await ensureSetupAPAssociation()
        let url = try endpoint(configURL, path: "config")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 8
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(command)
        let (data, response) = try await portalSession.data(for: request)
        try validate(response: response, data: data)
        if let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return raw["message"] as? String ?? raw["status"] as? String ?? "accepted"
        }
        return "accepted"
    }

    func joinSetupAP() async throws {
        try await joinWiFi(ssid: setupSSID, password: setupPassword)
    }

    func joinWiFi(ssid: String, password: String) async throws {
        let cleanSSID = ssid.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanSSID.isEmpty else {
            throw NetworkOnboardingError.wifiJoinFailed("Wi-Fi 名称不能为空。")
        }
        try await Task.detached {
            let device = try wifiDevice()
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
            var arguments = ["-setairportnetwork", device, cleanSSID]
            if !password.isEmpty { arguments.append(password) }
            process.arguments = arguments
            let output = Pipe()
            process.standardOutput = output
            process.standardError = output
            try process.run()
            process.waitUntilExit()
            let data = output.fileHandleForReading.readDataToEndOfFile()
            let message = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard process.terminationStatus == 0 else {
                throw NetworkOnboardingError.wifiJoinFailed(message)
            }
        }.value
    }

    func currentSSID() async -> String? {
        try? await Task.detached {
            let device = try wifiDevice()
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
            process.arguments = ["-getairportnetwork", device]
            let output = Pipe()
            process.standardOutput = output
            process.standardError = Pipe()
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            let text = String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            guard let separator = text.firstIndex(of: ":") else { return nil }
            return String(text[text.index(after: separator)...]).trimmingCharacters(in: .whitespacesAndNewlines)
        }.value
    }

    private func ensureSetupAPAssociation() async throws {
        if await currentSSID() != setupSSID {
            try await joinSetupAP()
            try await Task.sleep(nanoseconds: 700_000_000)
        }
    }

    private var portalSession: URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 5
        configuration.timeoutIntervalForResource = 10
        configuration.waitsForConnectivity = false
        configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        return URLSession(configuration: configuration)
    }

    private func endpoint(_ root: String, path: String) throws -> URL {
        let clean = root.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(clean)/\(path)") else {
            throw NetworkOnboardingError.invalidPortalURL
        }
        return url
    }

    private func validate(response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw NetworkOnboardingError.invalidResponse("设备没有返回 HTTP 状态。")
        }
        guard (200..<300).contains(http.statusCode) else {
            let raw = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])
            let message = raw?["error"] as? String ?? raw?["message"] as? String ?? "HTTP \(http.statusCode)"
            throw NetworkOnboardingError.invalidResponse(message)
        }
    }
}

private struct ScanResponse: Decodable {
    var networks: [NearbyWiFiNetwork]
}

private func wifiDevice() throws -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
    process.arguments = ["-listallhardwareports"]
    let output = Pipe()
    process.standardOutput = output
    process.standardError = Pipe()
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        throw NetworkOnboardingError.wifiInterfaceUnavailable
    }
    let lines = (String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "")
        .components(separatedBy: .newlines)
    for index in lines.indices where lines[index].contains("Hardware Port: Wi-Fi") || lines[index].contains("Hardware Port: AirPort") {
        guard lines.indices.contains(index + 1) else { continue }
        let line = lines[index + 1]
        if line.hasPrefix("Device:") {
            let device = line.replacingOccurrences(of: "Device:", with: "").trimmingCharacters(in: .whitespaces)
            if !device.isEmpty { return device }
        }
    }
    throw NetworkOnboardingError.wifiInterfaceUnavailable
}
