import AuthenticationServices
import Foundation

@MainActor
final class SystemAuth {
    private static let issuer = "https://auth.candyhouse.co"
    private static let redirect = "https://\(AppNavigation.callbackHost)\(AppNavigation.callbackPath)"
    private static let failure = "Native request failed; retry when connected"
    static var supported: Bool {
        if #available(iOS 17.4, macOS 14.4, *) { return true }
        return false
    }

    private final class Context: NSObject, ASWebAuthenticationPresentationContextProviding {
        let window: ASPresentationAnchor

        init(_ window: ASPresentationAnchor) {
            self.window = window
        }

        func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor { window }
    }

    private struct Request {
        let id = UUID()
        let deadline = ContinuousClock.now + .seconds(300)
        let state: String
        let reply: WebViewBridge.Reply
    }

    private var pending: Request?
    private var context: Context?
    private var session: ASWebAuthenticationSession?
    private var timeout: Task<Void, Error>?

    private static func parameters(_ raw: String, at endpoint: String, count: Int) -> [String: String]? {
        guard raw.hasPrefix(endpoint + "?"), !raw.contains("#") else { return nil }
        let pairs = raw.dropFirst(endpoint.count + 1).split(separator: "&", omittingEmptySubsequences: false)
        guard pairs.count == count else { return nil }
        var result: [String: String] = [:]
        for pair in pairs {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2, let value = parts[1].replacingOccurrences(of: "+", with: " ").removingPercentEncoding,
                  result.updateValue(value, forKey: String(parts[0])) == nil else { return nil }
        }
        return result
    }

    func begin(_ raw: String, state: String, reply: @escaping WebViewBridge.Reply) -> (UUID, URL)? {
        guard pending == nil, let url = URL(string: raw), url.absoluteString == raw,
              let query = Self.parameters(raw, at: Self.issuer + "/auth", count: 8),
              query["client_id"] == "app", query["redirect_uri"] == Self.redirect,
              query["response_type"] == "code", query["scope"] == "openid email",
              query["state"] == state, state.wholeMatch(of: #/[A-Za-z0-9_-]{16,128}/#) != nil,
              query["nonce"]?.wholeMatch(of: #/[A-Za-z0-9_-]{16,128}/#) != nil,
              query["code_challenge"]?.wholeMatch(of: #/[A-Za-z0-9_-]{43}/#) != nil,
              query["code_challenge_method"] == "S256" else { return nil }
        let request = Request(state: state, reply: reply)
        pending = request
        timeout = Task { [weak self] in
            try await Task.sleep(until: request.deadline, clock: .continuous)
            self?.finish(request.id, url: nil)
        }
        return (request.id, url)
    }

    func open(_ raw: String, state: String, window: ASPresentationAnchor, reply: @escaping WebViewBridge.Reply) {
        guard #available(iOS 17.4, macOS 14.4, *), let (id, url) = begin(raw, state: state, reply: reply) else {
            return reply(false, nil, Self.failure)
        }
        let callback = ASWebAuthenticationSession.Callback.https(host: AppNavigation.callbackHost, path: AppNavigation.callbackPath)
        let session = ASWebAuthenticationSession(url: url, callback: callback) { [weak self] url, error in
            Task { @MainActor in
                let cancelled = (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin
                self?.finish(id, url: error == nil ? url : nil, cancelled: cancelled)
            }
        }
        context = Context(window)
        session.presentationContextProvider = context
        self.session = session
        if !session.start() { finish(id, url: nil) }
    }

    @discardableResult
    func cancel(state: String? = nil) -> Bool {
        guard let pending, state == nil || state == pending.state else { return false }
        finish(pending.id, url: nil, cancelled: true)
        return true
    }

    func finish(_ id: UUID, url: URL?, cancelled: Bool = false, now: ContinuousClock.Instant = .now) {
        guard let request = pending, request.id == id else { return }
        pending = nil
        timeout?.cancel()
        timeout = nil
        session?.cancel()
        session = nil
        context = nil
        guard now < request.deadline else { return request.reply(false, nil, "auth_timeout") }
        if cancelled { return request.reply(false, nil, "auth_cancelled") }
        guard let url, let query = Self.parameters(url.absoluteString, at: Self.redirect, count: 3),
              query["state"] == request.state, query["iss"] == Self.issuer,
              query["code"]?.wholeMatch(of: #/[A-Za-z0-9_-]+/#) != nil else {
            return request.reply(false, nil, Self.failure)
        }
        request.reply(true, query, nil)
    }
}
