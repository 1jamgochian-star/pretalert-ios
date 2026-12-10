import SwiftUI
import WebKit
import Combine

struct SiteTab: View {
    @EnvironmentObject var nav: Navigare

    var body: some View {
        SiteWeb(url: nav.siteURL ?? URL(string: API.site + "/?source=ios")!, cerere: nav.cerere)
            .background(Color(red: 0.04, green: 0.05, blue: 0.10).ignoresSafeArea(edges: .top))  // fundalul site-ului sub ceas
    }
}

/// pretalert.ro într-un WKWebView. Contul (cookie-ul) e comun cu foile de alertă din browserul de magazine
/// (același WKWebsiteDataStore.default).
struct SiteWeb: UIViewRepresentable {
    let url: URL
    var laCreare: ((WKWebView) -> Void)? = nil   // foaia din browserul de magazin: butonul „înapoi”
    var cerere = 0                               // Navigare.cerere: aceeași adresă cerută din nou ⇒ se reîncarcă

    func makeCoordinator() -> C { C() }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .default()
        cfg.applicationNameForUserAgent = "Mobile/15E148 Safari/604.1 PretAlertiOS/1.0"
        // bara de jos a site-ului: aplicația are deja taburile native (altfel apar două bare)
        // + secțiunea 18+ (aceeași regulă ca în aplicația Android: clasa `ascuns-in-app` a site-ului)
        let css = ".mobile-nav,.ascuns-in-app{display:none!important}.aratat-in-app{display:block!important}"
        // „Continuă cu Apple” deasupra oricărui buton Google (ghidul App Store 4.8: login terț ⇒ și Apple);
        // click-ul pe Google e preluat nativ în decidePolicyFor (Google refuză logarea din WKWebView).
        let js = """
        (function(){var s=document.createElement('style');s.textContent="\(css)";document.documentElement.appendChild(s);
        document.querySelectorAll("a[href*='/login/google']").forEach(function(a){if(a.dataset.paApple)return;a.dataset.paApple=1;
        var b=document.createElement('a');b.href='#';b.className=a.className;b.textContent='\u{F8FF} Continuă cu Apple';
        b.style.cssText='background:#000;color:#fff;border:1px solid #000;margin-bottom:10px;display:flex;align-items:center;justify-content:center;gap:6px';
        b.addEventListener('click',function(e){e.preventDefault();window.webkit.messageHandlers.pa.postMessage('apple');});
        a.parentNode.insertBefore(b,a);});})();
        """
        cfg.userContentController.addUserScript(WKUserScript(source: js, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        cfg.userContentController.add(context.coordinator, name: "pa")
        if UserDefaults.standard.bool(forKey: "capturi") {   // doar pentru capturile App Store (fără bannerul de cookies)
            cfg.userContentController.addUserScript(WKUserScript(
                source: "try{localStorage.setItem('cookieConsent','rejected')}catch(e){}",
                injectionTime: .atDocumentStart, forMainFrameOnly: true))
            // mesajul rotativ „Țepel simte …” nu se mai stinge in captura (iesea „Țepel simte” gol)
            cfg.userContentController.addUserScript(WKUserScript(
                source: "var s=document.createElement('style');s.textContent='.tp-rot.tp-out,.tp-em.tp-out{opacity:1!important;transform:none!important}';document.head.appendChild(s)",
                injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        let w = WKWebView(frame: .zero, configuration: cfg)
        w.allowsBackForwardNavigationGestures = true
        w.navigationDelegate = context.coordinator
        w.uiDelegate = context.coordinator
        let rc = UIRefreshControl()
        rc.addTarget(context.coordinator, action: #selector(C.reincarca(_:)), for: .valueChanged)
        w.scrollView.refreshControl = rc
        context.coordinator.web = w
        context.coordinator.ultim = url
        context.coordinator.ultimaCerere = cerere   // altfel primul updateUIView reîncarcă (fără cookie-ul pa_app)
        laCreare?(w)
        // cookie-ul aplicației ÎNAINTE de prima cerere (regula geo Cloudflare îl caută; serverul îl pune și el la ?source=ios)
        let props: [HTTPCookiePropertyKey: Any] = [.name: "pa_app", .value: "1", .domain: ".pretalert.ro", .path: "/",
                                                   .secure: "TRUE", .expires: Date().addingTimeInterval(365 * 86400)]
        let co = context.coordinator
        if let c = HTTPCookie(properties: props) {
            // ultimul URL cerut (ex. notificare atinsa la pornire la rece, ajunsa intre timp in updateUIView), nu cel initial
            cfg.websiteDataStore.httpCookieStore.setCookie(c) { w.load(SiteWeb.cerere(co.ultim ?? url)) }
        } else {
            w.load(SiteWeb.cerere(url))
        }
        return w
    }

    /// Încărcările pornite de aplicație (lansare, „Istoric complet”, alertă) au referer pretalert.ro, ca un click pe
    /// site: regula nginx $strain_nou (vizitator din afara RO, fără referer ⇒ Turnstile) prindea recenzorii Apple.
    static func cerere(_ u: URL) -> URLRequest {
        var r = URLRequest(url: u)
        if u.host?.hasSuffix("pretalert.ro") == true { r.setValue(API.site + "/?source=ios", forHTTPHeaderField: "Referer") }
        return r
    }

    func updateUIView(_ w: WKWebView, context: Context) {
        if context.coordinator.ultim != url || context.coordinator.ultimaCerere != cerere {
            context.coordinator.ultim = url
            context.coordinator.ultimaCerere = cerere
            w.load(SiteWeb.cerere(url))
        }
    }

    @MainActor final class C: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var ultim: URL?
        var ultimaCerere = 0
        weak var web: WKWebView?

        func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) {
            switch m.body as? String {
            case "apple":
                Autentificare.shared.apple { [weak self] r in self?.web?.load(r) }
            // 12-07: notificări push — push.js întreabă starea / cere permisiunea (Notificari.swift)
            case "push-stare":
                Notificari.shared.stare { [weak self] v in self?.raspunsPush(v) }
            case "push":
                Notificari.shared.cere { [weak self] v in self?.raspunsPush(v) }
            case "push-opreste":   // „Dezactivează” din /profil: permisiunea nu se retrage din cod ⇒ ștergem tokenul de pe server
                stergeToken()
            default:
                break
            }
        }

        var abonament: AnyCancellable?
        var ultimaCale = ""
        static var ultimaTrimitere = Date.distantPast

        override init() {
            super.init()
            // tokenul vine asincron după permisiune ⇒ îl trimitem imediat ce apare (legat de contul din pagină)
            abonament = Notificari.shared.$token.compactMap { $0 }.removeDuplicates()
                .sink { [weak self] t in self?.trimiteToken(t, forta: true) }   // @Published emite in willSet: folosim valoarea primita
        }

        private func raspunsPush(_ v: String) {
            web?.evaluateJavaScript("window.paIOSPushStare && window.paIOSPushStare('\(v)')", completionHandler: nil)
        }

        /// Trimite tokenul APNs la /api/push/ios-token din pagină (cookie-ul de sesiune ⇒ legat de cont).
        /// Cel mult o dată pe minut, dar imediat după login (pagina de dinainte era /auth, /login sau /cont).
        private func trimiteToken(_ tok: String? = nil, forta: Bool) {
            guard let w = web, let t = tok ?? Notificari.shared.token, C.ePretAlert(w.url) else { return }
            // 12-09: pagina încă se încarcă (token venit din întrebarea de la pornire) ⇒ fetch-ul ar rula în documentul
            // care se închide și s-ar anula; nu marcăm trimiterea, o face didFinish
            if w.isLoading { return }
            if !forta && Date().timeIntervalSince(C.ultimaTrimitere) < 60 { return }
            C.ultimaTrimitere = Date()
            let js = "fetch('/api/push/ios-token',{method:'POST',credentials:'same-origin',headers:{'Content-Type':'application/json'}," +
                "body:JSON.stringify({token:'\(t)',mediu:'\(Notificari.shared.mediu)',email:(function(){try{return localStorage.getItem('pa_push_email')||''}catch(e){return ''}})()})}).catch(function(){})"
            w.evaluateJavaScript(js, completionHandler: nil)
        }

        /// doar pretalert.ro și subdomeniile lui (nu „evilpretalert.ro”)
        static func ePretAlert(_ u: URL?) -> Bool {
            guard let h = u?.host else { return false }
            return h == "pretalert.ro" || h.hasSuffix(".pretalert.ro")
        }

        private func stergeToken() {
            guard let w = web, let t = Notificari.shared.token, C.ePretAlert(w.url) else { return raspunsPush("oprit") }
            let js = "fetch('/api/push/ios-token',{method:'POST',credentials:'same-origin',headers:{'Content-Type':'application/json'}," +
                "body:JSON.stringify({token:'\(t)',sterge:1})}).catch(function(){})"
            w.evaluateJavaScript(js, completionHandler: nil)
            raspunsPush("oprit")
        }

        func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
            let cale = w.url?.path ?? ""
            let dupaLogin = ["/auth", "/login", "/cont"].contains { ultimaCale.hasPrefix($0) } && !cale.hasPrefix("/auth")
            ultimaCale = cale
            trimiteToken(forta: dupaLogin)
        }

        // iOS a eliberat procesul paginii (memorie, mai multe tab-uri web): altfel tab-ul rămâne alb
        func webViewWebContentProcessDidTerminate(_ w: WKWebView) { w.reload() }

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
            if Domenii.spreSafari(a), let u = a.request.url {
                UIApplication.shared.open(u)
                return decisionHandler(.cancel)
            }
            if u.host?.hasSuffix("pretalert.ro") == true, u.path == "/adulti" || u.path.hasPrefix("/adulti/") {
                return decisionHandler(.cancel)   // conținut 18+: nu în aplicația iPhone (rating 4+)
            }
            if u.host?.hasSuffix("pretalert.ro") == true, u.path == "/login/google" {
                Autentificare.shared.google { [weak self] r in self?.web?.load(r) }
                return decisionHandler(.cancel)
            }
            decisionHandler(.allow)
        }

        // target=_blank: îl deschidem în aceeași pagină
        func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let u = a.request.url { if Domenii.permis(u) { w.load(URLRequest(url: u)) } else { UIApplication.shared.open(u) } }
            return nil
        }
    }
}
