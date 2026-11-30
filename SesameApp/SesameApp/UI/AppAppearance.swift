import UIKit

/// Colors the page chose for what the APP draws outside it, kept so the next cold start uses them before the page loads.
struct AppAppearance: Equatable {
    private static let key = "appearance"
    private let values: [String: String]

    var dark: Bool { values["tone"] == "dark" }
    var background: UIColor { UIColor(hex: values["background"]) ?? .white }
    var bottom: UIColor { UIColor(hex: values["bottom"]) ?? background }
    var cover: UIColor? { UIColor(hex: values["cover"]) }

    init?(_ json: [String: Any]) {
        guard let background = json["background"] as? String, UIColor(hex: background) != nil else { return nil }
        var values = ["tone": json["tone"] as? String ?? "light", "background": background]
        for key in ["bottom", "cover"] {
            if let color = json[key] as? String, UIColor(hex: color) != nil { values[key] = color }
        }
        self.values = values
    }

    static var saved: AppAppearance {
        UserDefaults.standard.dictionary(forKey: key).flatMap(AppAppearance.init) ?? AppAppearance(["background": "#FFFFFF"])!
    }

    func save() {
        UserDefaults.standard.set(values, forKey: Self.key)
    }
}

private extension UIColor {
    convenience init?(hex: String?) {
        guard let hex, hex.count == 7, hex.hasPrefix("#"), let value = UInt32(hex.dropFirst(), radix: 16) else { return nil }
        self.init(
            red: CGFloat((value >> 16) & 0xff) / 255,
            green: CGFloat((value >> 8) & 0xff) / 255,
            blue: CGFloat(value & 0xff) / 255,
            alpha: 1
        )
    }
}
