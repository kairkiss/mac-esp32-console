import Foundation

struct ESP32DirectClient {
    var host: String

    func fetchOTAStatus() async throws -> OTAStatusSnapshot {
        let root = normalizedRoot()
        guard let url = URL(string: "\(root)/ota/status") else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.timeoutInterval = 4
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(OTAStatusSnapshot.self, from: data)
    }

    func uploadFirmware(fileURL: URL, otaToken: String, progress: @escaping @Sendable (Double) -> Void) async throws {
        let data = try Data(contentsOf: fileURL, options: [.mappedIfSafe])
        let root = normalizedRoot()
        guard let url = URL(string: "\(root)/ota/upload") else { throw URLError(.badURL) }
        let boundary = "MacESP32Boundary-\(UUID().uuidString)"

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "content-type")
        request.setValue(fileURL.lastPathComponent, forHTTPHeaderField: "x-firmware-name")
        if !otaToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            request.setValue(otaToken.trimmingCharacters(in: .whitespacesAndNewlines), forHTTPHeaderField: "X-OTA-Token")
        }

        progress(0.05)
        let body = multipartBody(data: data, filename: fileURL.lastPathComponent, boundary: boundary)
        progress(0.20)
        let (_, response) = try await URLSession.shared.upload(for: request, from: body)
        progress(1.0)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
    }

    private func multipartBody(data: Data, filename: String, boundary: String) -> Data {
        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"firmware\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: application/octet-stream\r\n\r\n".data(using: .utf8)!)
        body.append(data)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        return body
    }

    private func normalizedRoot() -> String {
        if host.hasPrefix("http://") || host.hasPrefix("https://") {
            return host.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        }
        return "http://\(host)"
    }
}
