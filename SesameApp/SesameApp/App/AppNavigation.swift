import Foundation

/// 推播和連結共用一個入口。Biz 尚未就緒時，只在記憶體保留最近一次導覽。
@MainActor
enum AppNavigation {
    case route(String)
    case webPage(URL)

    static var present: ((AppNavigation) -> Bool)?
    private static var pending: AppNavigation?

    func open() {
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
