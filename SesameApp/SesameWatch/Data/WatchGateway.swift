import Foundation
import SesameSDK

/// The Watch's `SesameGateway`, read from the iPhone app's `sesamegateway.json`; without it the Watch only uses Bluetooth.
enum WatchGateway {
    /// Same Keychain key as the iPhone app; the Watch keeps its own value.
    private static let appIdentifyKey = "co.candyhouse.sesame2.AppIdentifyID"

#if DEBUG
    private static let debug = true
#else
    private static let debug = false
#endif

    private static let gateway = Result {
        try SesameGateway(debug: debug, appIdentifyId: appIdentifyId())
    }

    static func get() throws -> SesameGateway {
        try gateway.get()
    }

    private static func appIdentifyId() -> String {
        if let existing = CHKeychain.string(forKey: appIdentifyKey), !existing.isEmpty { return existing }
        let id = "ap-northeast-1:" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        CHKeychain.setString(id, forKey: appIdentifyKey)
        return id
    }
}
