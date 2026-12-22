import Foundation

/// 一次交接只属于创建它的子页。身份域的 Cookie 始终由 WebView 自己管理。
@MainActor
final class ShopAuth {
    private static let auth = "https://auth.candyhouse.co"
    private static let stores = ["global": "candyhouse.co", "jp": "jp.candyhouse.co"]
    private static let customers = ["global": "shopusa.candyhouse.co", "jp": "shop.candyhouse.co"]

    static func isStore(_ url: URL?) -> Bool {
        guard let host = url?.host?.lowercased() else { return false }
        return stores.values.contains(host) || customers.values.contains(host)
    }

    private let store: String
    let visit: String
    let start: URL
    private let ready: String
    private var pending: ((String?, String?) -> Void)?
    private var id: String?
    private var target: String?
    private var themed: String?
    private var handoff: String?
    var exchanging: Bool { target != nil }
    private(set) var deadline: ContinuousClock.Instant

    init?(store: String, visit: String, now: ContinuousClock.Instant = .now, reply: @escaping (String?, String?) -> Void) {
        guard Self.stores[store] != nil, UUID(uuidString: visit)?.uuidString.lowercased() == visit,
              let url = URL(string: "\(Self.auth)/shop/start?store=\(store)&visit=\(visit)") else { return nil }
        self.store = store
        self.visit = visit
        start = url
        ready = "\(Self.auth)/shop/ready?store=\(store)&visit=\(visit)&id="
        pending = reply
        deadline = now + .seconds(60)
    }

    func receive(_ url: URL, from: URL?, mainFrame: Bool, now: ContinuousClock.Instant = .now) -> Bool {
        guard let reply = pending, mainFrame, from?.absoluteString == start.absoluteString, now < deadline,
              url.absoluteString.hasPrefix(ready) else { return false }
        let challenge = String(url.absoluteString.dropFirst(ready.count))
        guard UUID(uuidString: challenge)?.uuidString.lowercased() == challenge else { return false }
        id = challenge
        pending = nil
        deadline = now + .seconds(30)
        reply(challenge, nil)
        return true
    }

    func exchange(store: String, visit: String, id: String, path: String, handoff: String?, now: ContinuousClock.Instant = .now) -> URL? {
        guard now < deadline, store == self.store, visit == self.visit, id == self.id, target == nil,
              let host = Self.stores[store], path.hasPrefix("/"), !path.hasPrefix("//"), !path.contains("#"), !path.contains("\\") else { return nil }
        if let handoff, handoff.wholeMatch(of: #/[a-f0-9]{64}/#) == nil { return nil }
        target = "https://\(host)\(path)"
        self.handoff = handoff
        deadline = now + .seconds(30)
        return URL(string: "\(Self.auth)/shop/exchange?store=\(store)&id=\(id)")
    }

    func allows(_ url: URL) -> Bool {
        let raw = url.absoluteString
        guard target != nil, let id else { return pending != nil && raw == start.absoluteString }
        if raw == "\(Self.auth)/shop/exchange?store=\(store)&id=\(id)" { return true }
        if raw.hasPrefix(Self.auth + "/auth/") || raw.hasPrefix(Self.auth + "/auth?") || raw == Self.auth + "/auth" { return true }
        guard let host = url.host, host == Self.stores[store] || host == Self.customers[store] else { return false }
        return raw == "https://\(host)" || raw.hasPrefix("https://\(host)/")
    }

    func arrived(_ url: URL) {
        guard url.absoluteString == target, var page = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }
        // 两店主题会在加载结束前用 replaceState 移除入口标记。
        let query = page.percentEncodedQuery?.split(separator: "&").filter { $0 != "sesameApp=1" }.joined(separator: "&")
        page.percentEncodedQuery = query == "" ? nil : query
        themed = page.string
    }

    func finish(_ url: URL, now: ContinuousClock.Instant = .now) -> String? {
        guard let target, url.absoluteString == target || url.absoluteString == themed, now < deadline else { return nil }
        id = nil
        self.target = nil
        return handoff ?? ""
    }

    func cancel(_ error: String) {
        let reply = pending
        pending = nil
        id = nil
        target = nil
        reply?(nil, error)
    }
}
