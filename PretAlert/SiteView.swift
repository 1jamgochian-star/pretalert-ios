import SwiftUI
import WebKit

struct SiteTab: View {
    @EnvironmentObject var nav: Navigare

    var body: some View {
        SiteWeb(url: nav.siteURL ?? URL(string: API.site + "/?din=ios")!)
    }
}

/// pretalert.ro într-un WKWebView. Contul (cookie-ul) e comun cu foile de alertă din browserul de magazine
/// (același WKWebsiteDataStore.default).
struct SiteWeb: UIViewRepresentable {
    let url: URL

    func makeCoordinator() -> C { C() }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .default()
        cfg.applicationNameForUserAgent = "Mobile/15E148 Safari/604.1 PretAlertiOS/1.0"
        // Google nu permite autentificarea în WebView (eroare disallowed_useragent). Până la versiunea cu
        // „Sign in with Apple” + Google prin ASWebAuthenticationSession, în aplicație rămâne contul cu email.
        let css = "a[href*='/login/google']{display:none!important}"
        let js = "(function(){var s=document.createElement('style');s.textContent=\"\(css)\";document.documentElement.appendChild(s);})();"
        cfg.userContentController.addUserScript(WKUserScript(source: js, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        let w = WKWebView(frame: .zero, configuration: cfg)
        w.allowsBackForwardNavigationGestures = true
        w.navigationDelegate = context.coordinator
        w.uiDelegate = context.coordinator
        let rc = UIRefreshControl()
        rc.addTarget(context.coordinator, action: #selector(C.reincarca(_:)), for: .valueChanged)
        w.scrollView.refreshControl = rc
        context.coordinator.web = w
        context.coordinator.ultim = url
        w.load(URLRequest(url: url))
        return w
    }

    func updateUIView(_ w: WKWebView, context: Context) {
        if context.coordinator.ultim != url {
            context.coordinator.ultim = url
            w.load(URLRequest(url: url))
        }
    }

    @MainActor final class C: NSObject, WKNavigationDelegate, WKUIDelegate {
        var ultim: URL?
        weak var web: WKWebView?

        @objc func reincarca(_ rc: UIRefreshControl) {
            web?.reload()
            rc.endRefreshing()
        }

        func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let u = a.request.url else { return decisionHandler(.cancel) }
            let schema = u.scheme ?? ""
            if !["http", "https", "about", "blob", "data"].contains(schema) {
                UIApplication.shared.open(u)          // mailto:, tel:, itms-apps: …
                return decisionHandler(.cancel)
            }
            decisionHandler(.allow)
        }

        // target=_blank: îl deschidem în aceeași pagină
        func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let u = a.request.url { w.load(URLRequest(url: u)) }
            return nil
        }
    }
}
