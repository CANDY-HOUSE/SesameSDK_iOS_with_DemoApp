import UIKit
import WebKit

@MainActor
final class ExternalPage: NSObject, WKNavigationDelegate {
    private let container = UIView()
    private let web: WKWebView
    private let progress = UIActivityIndicatorView(style: .large)
    private let openExternal: (URL) -> Void
    private let closed: (Bool) -> Void
    private var shop: ShopAuth?
    private var storePage: Bool
    private var timeout: Task<Void, Error>?

    init(url: URL, shop: ShopAuth?, in parent: UIView, openExternal: @escaping (URL) -> Void, closed: @escaping (Bool) -> Void) {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        web = WKWebView(frame: .zero, configuration: configuration)
        self.shop = shop
        storePage = shop != nil || ShopAuth.isStore(url)
        self.openExternal = openExternal
        self.closed = closed
        super.init()
        container.backgroundColor = parent.backgroundColor
        container.translatesAutoresizingMaskIntoConstraints = false
        let back = UIButton(type: .system)
        back.setImage(UIImage(systemName: "chevron.backward"), for: .normal)
        back.tintColor = .label
        back.accessibilityLabel = NSLocalizedString("Back", comment: "")
        back.translatesAutoresizingMaskIntoConstraints = false
        back.addAction(UIAction { [weak self] _ in self?.back() }, for: .touchUpInside)
        web.translatesAutoresizingMaskIntoConstraints = false
        web.navigationDelegate = self
        progress.color = .sesameGreen
        progress.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(back)
        container.addSubview(web)
        container.addSubview(progress)
        parent.addSubview(container)
        let guide = parent.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: guide.topAnchor),
            container.bottomAnchor.constraint(equalTo: guide.bottomAnchor),
            container.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: guide.trailingAnchor),
            back.topAnchor.constraint(equalTo: container.topAnchor),
            back.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            back.widthAnchor.constraint(equalToConstant: 48),
            back.heightAnchor.constraint(equalToConstant: 48),
            web.topAnchor.constraint(equalTo: back.bottomAnchor),
            web.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            web.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            progress.centerXAnchor.constraint(equalTo: web.centerXAnchor),
            progress.centerYAnchor.constraint(equalTo: web.centerYAnchor)
        ])
        progress.startAnimating()
        watchDeadline()
        web.load(URLRequest(url: url))
    }

    private func watchDeadline() {
        guard let deadline = shop?.deadline else { return }
        timeout?.cancel()
        timeout = Task { [weak self] in
            try await Task.sleep(until: deadline, clock: .continuous)
            guard let self, self.shop?.deadline == deadline else { return }
            self.close(error: "shop_timeout")
        }
    }

    func exchange(store: String, visit: String, id: String, path: String, handoff: String?) -> Bool {
        guard let url = shop?.exchange(store: store, visit: visit, id: id, path: path, handoff: handoff) else { return false }
        watchDeadline()
        web.load(URLRequest(url: url))
        return true
    }

    @discardableResult
    func closeShop(visit: String? = nil) -> Bool {
        guard storePage, visit == nil || visit == shop?.visit else { return false }
        close()
        return true
    }

    func back() {
        if shop == nil, let item = web.backForwardList.backItem, !AppNavigation.isAuthCallback(item.url) {
            web.goBack()
        } else {
            close()
        }
    }

    func close(error: String = "shop_cancelled") {
        guard container.superview != nil else { return }
        web.navigationDelegate = nil
        web.stopLoading()
        timeout?.cancel()
        let failed = error != "shop_cancelled" && shop?.exchanging == true
        shop?.cancel(error)
        shop = nil
        container.removeFromSuperview()
        closed(failed)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let shop, navigationAction.targetFrame?.isMainFrame != false {
            guard navigationAction.targetFrame != nil, let url = navigationAction.request.url else { return decisionHandler(.cancel) }
            if shop.receive(url, from: webView.url, mainFrame: navigationAction.sourceFrame.isMainFrame && navigationAction.request.httpMethod == "GET") {
                watchDeadline()
                return decisionHandler(.cancel)
            }
            return decisionHandler(shop.allows(url) ? .allow : .cancel)
        }
        if let url = navigationAction.request.url, AppNavigation.isAuthCallback(url) { return decisionHandler(.cancel) }
        guard navigationAction.targetFrame?.isMainFrame != false, let url = navigationAction.request.url else {
            return decisionHandler(.allow)
        }
        if AppNavigation.openAssistantLink(url) {
            return decisionHandler(.cancel)
        }
        switch url.scheme?.lowercased() {
        case "https":
            if navigationAction.targetFrame == nil {
                webView.load(navigationAction.request)
                return decisionHandler(.cancel)
            }
            decisionHandler(.allow)
        case "http", "mailto", "tel":
            openExternal(url)
            decisionHandler(.cancel)
        default:
            decisionHandler(.cancel)
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        progress.startAnimating()
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if response.isForMainFrame, let url = response.response.url {
            if ShopAuth.isStore(url) { storePage = true }
            if let shop, !shop.allows(url) || ((response.response as? HTTPURLResponse)?.statusCode ?? 0) >= 400 {
                decisionHandler(.cancel)
                return close(error: "shop_failed")
            }
            shop?.arrived(url)
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if let shop {
            guard let url = webView.url, let code = shop.finish(url) else { return }
            self.shop = nil
            timeout?.cancel()
            let signal = code.isEmpty ? "window.dispatchEvent(new Event('biz-shop:ready'))" : "location.replace(target + '#assistant=' + code)"
            webView.callAsyncJavaScript("if (location.href === target) \(signal)",
                                        arguments: ["target": url.absoluteString, "code": code], in: nil, in: .defaultClient)
        }
        progress.stopAnimating()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if shop != nil { return close(error: "shop_failed") }
        progress.stopAnimating()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if shop != nil {
            let error = error as NSError
            if error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled { return }
            if error.domain == WKError.errorDomain && error.code == 102 { return }
            return close(error: "shop_failed")
        }
        progress.stopAnimating()
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        close(error: "shop_failed")
    }

}
