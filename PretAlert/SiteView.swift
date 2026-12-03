import SwiftUI
import WebKit

struct SiteTab: View {
    @EnvironmentObject var nav: Navigare

    var body: some View {
        SiteWeb(url: nav.siteURL ?? URL(string: API.site + "/?source=ios")!)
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
        // + bara de jos a site-ului: aplicația are deja taburile native (altfel apar două bare)
        let css = "a[href*='/login/google'],.mobile-nav{display:none!important}"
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
        // cookie-ul aplicației ÎNAINTE de prima cerere (regula geo Cloudflare îl caută; serverul îl pune și el la ?source=ios)
        let props: [HTTPCookiePropertyKey: Any] = [.name: "pa_app", .value: "1", .domain: ".pretalert.ro", .path: "/",
                                                   .secure: "TRUE", .expires: Date().addingTimeInterval(365 * 86400)]
        if let c = HTTPCookie(properties: props) {
            cfg.websiteDataStore.httpCookieStore.setCookie(c) { w.load(URLRequest(url: url)) }
        } else {
            w.load(URLRequest(url: url))
        }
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
