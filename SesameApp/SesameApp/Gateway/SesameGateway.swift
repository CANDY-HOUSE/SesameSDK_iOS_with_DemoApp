import Foundation
import SesameSDK

/// REST access for system entry points (Siri, Watch) that run without the web UI: devices behind a WM2 / Hub3,
/// and on the Watch also guest-key signing, history and battery upload.
/// Requests carry the API key; a device command also carries a signature made with the device key.
struct SesameGateway: Sendable {
    struct Shadow {
        /// At least one WM2 / Hub3 reports the device as connected, and the server lets this key use it.
        let gatewayOnline: Bool
        let mechStatus: Data?
        let batteryPercentage: Int?
    }

    enum GatewayError: Error {
        case notConfigured, invalidKey, invalidResponse
        case http(status: Int, body: Data)
    }

    let endpoint: URL
    private let apiKey: String
    private let appIdentifyId: String

    /// 從主套件讀取 `sesamegateway.json`（API 金鑰與端點）。
    init(debug: Bool, appIdentifyId: String) throws {
        guard let url = Bundle.main.url(forResource: "sesamegateway", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let apiKey = json["apiKey"] as? String,
              let endpoint = (json[debug ? "debugEndpoint" : "releaseEndpoint"] as? String).flatMap(URL.init(string:)) else {
            throw GatewayError.notConfigured
        }
        self.endpoint = endpoint
        self.apiKey = apiKey
        self.appIdentifyId = appIdentifyId
    }

    /// The server marks guest keys `bleOnly` while they may not use a gateway.
    func shadow(key: CHDeviceKey) async throws -> Shadow {
        let data = try await request("GET", "/device/v1/sesame2/\(key.deviceUUID.uuidString)", body: nil,
                                     guestKeyId: key.isGuestKey ? key.secretKey : nil)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw GatewayError.invalidResponse }
        let gateways = json["wm2s"] as? [String: String] ?? [:]
        let online = gateways.values.contains { $0 != "00" }
        return Shadow(
            gatewayOnline: online && json["bleOnly"] as? Bool != true,
            mechStatus: (json["mechst"] as? String).flatMap(Data.init(hex:)),
            batteryPercentage: online ? json["batteryPercentage"] as? Int : nil
        )
    }

    /// Sends one item code (lock 82, unlock 83, toggle 88, click 89, …) through the device's gateway.
    /// `history` is the tag recorded by the device; the hex `secretKey` signs the request time as the firmware expects.
    /// A guest key only sends its id: the server decides whether to sign for it.
    func send(command: UInt8, key: CHDeviceKey, history: Data) async throws {
        var json: [String: Any] = ["cmd": Int(command), "history": history.base64EncodedString()]
        if key.isGuestKey {
            json["guestKeyId"] = key.secretKey
        } else {
            guard let secretKey = Data(hex: key.secretKey), secretKey.count == 16 else { throw GatewayError.invalidKey }
            let timestamp = withUnsafeBytes(of: UInt32(Date().timeIntervalSince1970).littleEndian) { Data($0) }
            let sign = CMAC.aes(timestamp.subdata(in: 1..<4), key: secretKey).prefix(4)
            json["sign"] = sign.map { String(format: "%02x", $0) }.joined()
        }
        _ = try await request("POST", "/device/v1/iot/sesame2/\(key.deviceUUID.uuidString)", body: JSONSerialization.data(withJSONObject: json))
    }

    /// Restricted (guest) keys log in with a token the server signs. `guestKeyId` is the key's `secretKey` field,
    /// which for guest keys only identifies the key; the real secret stays on the server.
    func sign(deviceId: UUID, token: String, guestKeyId: String) async throws -> String {
        let body = try JSONSerialization.data(withJSONObject: ["deviceId": deviceId.uuidString, "token": token, "secretKey": guestKeyId])
        let data = try await request("POST", "/device/v1/sesame2/sign", body: body)
        guard let signed = String(data: data, encoding: .utf8), !signed.isEmpty else { throw GatewayError.invalidResponse }
        return signed
    }

    /// Uploads one history record read over Bluetooth; OS3 records are marked with type 5, as in the native app.
    func postHistory(deviceId: UUID, historyHex: String, os3: Bool) async throws {
        var json: [String: Any] = ["s": deviceId.uuidString, "v": historyHex]
        if os3 { json["t"] = "5" }
        _ = try await request("POST", "/device/v1/sesame2/historys", body: JSONSerialization.data(withJSONObject: json))
    }

    /// Uploads the battery voltage read over Bluetooth; the server records it and returns the percentage.
    func battery(deviceId: UUID, payload: String) async throws -> Int {
        let body = try JSONSerialization.data(withJSONObject: ["payload": payload])
        let data = try await request("POST", "/device/v1/sesame5/\(deviceId.uuidString)/battery", body: body)
        guard let percentage = (try JSONSerialization.jsonObject(with: data) as? [String: Any])?["batteryPercentage"] as? Int else {
            throw GatewayError.invalidResponse
        }
        return percentage
    }

    private func request(_ method: String, _ path: String, body: Data?, guestKeyId: String? = nil) async throws -> Data {
        guard let url = URL(string: endpoint.absoluteString + path) else { throw GatewayError.invalidResponse }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(appIdentifyId, forHTTPHeaderField: "AppIdentifyID")
        request.setValue(guestKeyId, forHTTPHeaderField: "X-Guest-Key-Id")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw GatewayError.invalidResponse }
        guard 200..<300 ~= status else { throw GatewayError.http(status: status, body: data) }
        return data
    }
}

private extension Data {
    init?(hex: String) {
        guard hex.count % 2 == 0 else { return nil }
        var bytes: [UInt8] = []
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            guard let byte = UInt8(hex[index..<next], radix: 16) else { return nil }
            bytes.append(byte)
            index = next
        }
        self.init(bytes)
    }
}
