import Foundation

/// 推播和連結共用一個入口。Biz 尚未就緒時，只在記憶體保留最近一次導覽。
@MainActor
enum AppNavigation {
    case route(String)
    case webPage(URL)

    static let callbackHost = "biz.candyhouse.co"
    static let callbackPath = "/auth/app/callback"
    static var present: ((AppNavigation) -> Bool)?
    private static var pending: AppNavigation?

    static func isAuthCallback(_ url: URL) -> Bool {
        let path = url.standardized.path(percentEncoded: false)
        return path == callbackPath || url.host?.lowercased() == "auth.candyhouse.co" &&
            ["/shop/start", "/shop/ready", "/shop/exchange"].contains(path)
    }

    func open() {
        switch self {
        case .route(let route):
            if let url = URL(string: route), Self.isAuthCallback(url) { return }
        case .webPage(let url):
            if Self.isAuthCallback(url) { return }
        }
        Self.pending = self
        Self.deliverPending()
    }

    static func deliverPending() {
        guard let target = pending, present?(target) == true else { return }
        pending = nil
    }

    // 只接收完整的交接連結，交由 Biz 驗證身分並解析目的地。
    static func openAssistantLink(_ url: URL) -> Bool {
        guard let code = url.fragment, code.utf8.count == 64,
              code.allSatisfy({ $0.isASCII && $0.isHexDigit && !$0.isUppercase }),
              url.absoluteString == "https://biz.candyhouse.co/assistant#\(code)" else { return false }
        route("/assistant#\(code)").open()
        return true
    }
}
