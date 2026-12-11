import Foundation
import SesameSDK

enum AppIdentity {
    /// Same Keychain key the previous native app used, so an upgrade keeps its identity.
    private static let key = "co.candyhouse.sesame2.AppIdentifyID"

    static func get() -> String {
        if let existing = CHKeychain.string(forKey: key), !existing.isEmpty { return existing }
        let id = "ap-northeast-1:" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        CHKeychain.setString(id, forKey: key)
        return id
    }
}
