import SwiftUI
import WebKit

/// Magazinul într-un WKWebView, cu panoul nostru nativ sub pagină (ca „Cumpără cu PretAlert” din Android).
/// Pe fiecare URL nou (inclusiv navigări SPA prin pushState, prinse cu KVO pe `url`) întrebăm /api/ext/lookup;
/// panoul apare doar când produsul e găsit în baza noastră.
@MainActor final class StareBrowser: ObservableObject {
    @Published var titlu = ""
    @Published var progres: Double = 0
    @Published var poateInapoi = false
    @Published var info: Lookup? = nil
    @Published var pretPagina: Double? = nil
    weak var web: WKWebView?
    private var gen = 0
    private var ultim = ""

    func urlNou(_ u: URL?) {
        guard let u, ["http", "https"].contains(u.scheme ?? "") else { return }
        var c = URLComponents(url: u, resolvingAgainstBaseURL: false)
        c?.query = nil
        c?.fragment = nil
        let cheie = c?.string ?? u.absoluteString
        if cheie == ultim { return }
        ultim = cheie
        gen += 1
        let g = gen
        pretPagina = nil
        Task {
            let l = await API.lookup(cheie)
            guard g == self.gen else { return }
            self.info = (l?.found == true) ? l : nil
            if self.info != nil { self.citestePret(g, dupa: 1.5) }
        }
    }

    /// Prețul din JSON-LD-ul paginii (ce vede omul acum) — afișat ca „pe pagină”.
    private func citestePret(_ g: Int, dupa: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + dupa) { [weak self] in
            guard let self, g == self.gen, let w = self.web else { return }
            w.evaluateJavaScript(JSPagina.pret) { r, _ in
                guard g == self.gen, let s = r as? String, let d = s.data(using: .utf8),
                      let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                      let p = (o["p"] as? NSNumber)?.doubleValue, p > 0 else { return }
                let moneda = (o["c"] as? String ?? "").uppercased()
                if moneda.isEmpty || moneda == "RON" { self.pretPagina = p }
            }
        }
    }
}

enum JSPagina {
    static let pret = """
    (function(){try{var p=0,c='';
    document.querySelectorAll('script[type="application/ld+json"]').forEach(function(s){try{
      var j=JSON.parse(s.textContent);var a=[].concat(j&&j['@graph']?j['@graph']:j);
      a.forEach(function(o){if(!o||p>0)return;var t=[].concat(o['@type']||'').join(',');
        if(!/Product/.test(t))return;var of=[].concat(o.offers||[])[0]||{};
        var v=parseFloat(of.price||of.lowPrice||(of.priceSpecification||{}).price);
        if(v>0){p=v;c=of.priceCurrency||'';}});
    }catch(e){}});
    return JSON.stringify({p:p,c:c});}catch(e){return '';}})()
    """
}

struct MagazinBrowser: View {
    let magazin: Magazin
    let start: URL
    @StateObject private var st = StareBrowser()
    @State private var deschis = UserDefaults.standard.bool(forKey: "panouDeschis")
    @State private var pagina: PaginaPA? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Button { dismiss() } label: { Image(systemName: "xmark") }
                Button { st.web?.goBack() } label: { Image(systemName: "chevron.left") }
                    .disabled(!st.poateInapoi)
                VStack(alignment: .leading, spacing: 0) {
                    Text(magazin.nume).font(.subheadline.bold())
                    Text(st.titlu).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Button { st.web?.reload() } label: { Image(systemName: "arrow.clockwise") }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            ProgressView(value: st.progres)
                .tint(Color(hex: magazin.culoare))
                .opacity(st.progres < 1 ? 1 : 0)
            BrowserWeb(start: start, st: st)
            if let i = st.info {
                PanouPret(info: i, pretPagina: st.pretPagina, deschis: $deschis) { u in
                    pagina = PaginaPA(url: u)
                }
                .transition(.move(edge: .bottom))
            }
        }
        .animation(.snappy, value: st.info?.url)
        .sheet(item: $pagina) { p in
            PaginaPAFoaie(url: p.url) { u in   // „Acasă”: închide browserul magazinului (ia și foaia), pagina se vede cu taburile
                dismiss()
                DispatchQueue.main.async { nav.deschideSite(u.absoluteString) }
            }
        }
    }
    @EnvironmentObject private var nav: Navigare
}

/// Pagina pretalert.ro peste browserul de magazin (istoric, alertă). Site-ul își ascunde bara de jos în aplicație
/// (taburile native o înlocuiesc), dar foaia acoperă taburile ⇒ fără bara asta omul rămânea fără ieșire (12-07).
struct PaginaPAFoaie: View {
    let url: URL
    let acasa: (URL) -> Void
    @State private var web: WKWebView?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 18) {
                Button("Închide") { dismiss() }.bold()
                Button { web?.goBack() } label: { Image(systemName: "chevron.left") }
                Spacer()
                Button {   // dacă foaia a ajuns pe un magazin, Acasă deschide pagina noastră de pornire
                    let cur = web?.url
                    acasa(cur?.host?.hasSuffix("pretalert.ro") == true ? cur! : url)
                } label: { Label("Acasă", systemImage: "house") }
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
            SiteWeb(url: url, laCreare: { w in DispatchQueue.main.async { web = w } })
        }
        .tint(Color(hex: "#F97316"))
    }
}

struct BrowserWeb: UIViewRepresentable {
    let start: URL
    let st: StareBrowser

    func makeCoordinator() -> C { C() }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .default()
        cfg.applicationNameForUserAgent = "Mobile/15E148 Safari/604.1"
        if UserDefaults.standard.bool(forKey: "capturi") {   // doar capturile App Store din CI: închide fereastra de cookies
            cfg.userContentController.addUserScript(WKUserScript(source: """
            setTimeout(function(){var b=[].slice.call(document.querySelectorAll('button,a')).find(function(e){
            return /^\\s*accept/i.test(e.textContent||'')});if(b)b.click();},4000);
            """, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        let w = WKWebView(frame: .zero, configuration: cfg)
        w.allowsBackForwardNavigationGestures = true
        w.navigationDelegate = context.coordinator
        w.uiDelegate = context.coordinator
        st.web = w
        let st = self.st
        context.coordinator.obs = [
            w.observe(\.url, options: [.new]) { w, _ in Task { @MainActor in st.urlNou(w.url) } },
            w.observe(\.estimatedProgress, options: [.new]) { w, _ in Task { @MainActor in st.progres = w.estimatedProgress } },
            w.observe(\.title, options: [.new]) { w, _ in Task { @MainActor in st.titlu = w.title ?? "" } },
            w.observe(\.canGoBack, options: [.new]) { w, _ in Task { @MainActor in st.poateInapoi = w.canGoBack } },
        ]
        w.load(URLRequest(url: start))
        return w
    }

    func updateUIView(_ w: WKWebView, context: Context) {}

    @MainActor final class C: NSObject, WKNavigationDelegate, WKUIDelegate {
        var obs: [NSKeyValueObservation] = []

        func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if let u = a.request.url, !["http", "https", "about", "blob", "data"].contains(u.scheme ?? "") {
                UIApplication.shared.open(u)
                return decisionHandler(.cancel)
            }
            if Domenii.spreSafari(a), let u = a.request.url {
                UIApplication.shared.open(u)
                return decisionHandler(.cancel)
            }
            decisionHandler(.allow)
        }

        func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let u = a.request.url { if Domenii.permis(u) { w.load(URLRequest(url: u)) } else { UIApplication.shared.open(u) } }
            return nil
        }
    }
}
