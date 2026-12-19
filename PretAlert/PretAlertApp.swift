import SwiftUI

@main
struct PretAlertApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate   // 12-07: notificări push (Notificari.swift)

    var body: some Scene {
        WindowGroup { Radacina() }
    }
}

/// Starea de navigare comună: tab-ul curent și pagina pretalert.ro de deschis în „Acasă”.
/// Argumentele de lansare (`-tab magazine`, `-deschide <url>`) ajung în UserDefaults — folosite la capturile din CI.
@MainActor final class Navigare: ObservableObject {
    @Published var tab: String = UserDefaults.standard.string(forKey: "tab") ?? "acasa"
    @Published var siteURL: URL? = UserDefaults.standard.string(forKey: "site").flatMap { URL(string: $0) }

    /// Crește la fiecare cerere de navigare: SiteWeb reîncarcă și când URL-ul e același ca data trecută.
    @Published var cerere = 0

    /// Paginile deschise în tab-ul „Mai mult” (atingerea din nou a tab-ului revine la listă).
    @Published var caleMaiMult = NavigationPath()
    @Published var cerereOferte = 0   // re-tap pe „Oferte” ⇒ /hot-deals de la început

    func deschideSite(_ s: String?) {
        guard let s, let u = URL(string: s) else { return }
        siteURL = u
        cerere += 1
        tab = "acasa"
    }

    /// 12-07: atingerea tabului pe care ești deja (Acasă pe o pagină de produs) nu făcea nimic ⇒ pagina principală.
    var selectie: Binding<String> {
        Binding(get: { self.tab }, set: { nou in
            if nou == self.tab && nou == "acasa" { self.deschideSite(API.site + "/?source=ios") }
            if nou == self.tab && nou == "mai" { self.caleMaiMult = NavigationPath() }
            if nou == self.tab && nou == "oferte" { self.cerereOferte += 1 }
            self.tab = nou
        })
    }
}

struct Radacina: View {
    @StateObject private var nav = Navigare()

    var body: some View {
        TabView(selection: nav.selectie) {
            // 12-07: 5 butoane, ca bara aplicației Android (Acasă/Oferte/…/Mai mult) + funcțiile native
            SiteTab()
                .tabItem { Label("Acasă", systemImage: "house") }.tag("acasa")
            OferteTab()
                .tabItem { Label("Oferte", systemImage: "bolt") }.tag("oferte")
            ScannerView()
                .tabItem { Label("Scanează", systemImage: "barcode.viewfinder") }.tag("scaneaza")
            MagazineView()
                .tabItem { Label("Magazine", systemImage: "bag") }.tag("magazine")
            MaiMultView()
                .tabItem { Label("Mai mult", systemImage: "ellipsis") }.tag("mai")
        }
        .tint(Color(hex: "#F97316"))
        .environmentObject(nav)
        .onAppear { Notificari.shared.deschide = { [weak nav] u in nav?.deschideSite(u) } }   // atingerea unei notificări
        .modifier(IntrebarePush())   // 12-09: permisiunea push la prima deschidere (Notificari.swift)
        .task {
            // 12-19: măsurarea reclamelor Meta — pornește dacă există acord; altfel întreabă, dar doar după ce
            // întrebarea de notificări a primit răspuns (altfel o pune IntrebarePush, după „Continuă”)
            Masurare.laPornire()
            try? await Task.sleep(for: .seconds(3))
            Notificari.shared.stare { v in if v != "default" { Task { @MainActor in Masurare.cere() } } }
        }
    }
}

extension Color {
    init(hex: String?) {
        var s = (hex ?? "#F97316").trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        let v = UInt64(s, radix: 16) ?? 0xF97316
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

/// Pagină pretalert.ro deschisă peste ecranul curent (alertă, istoric complet).
struct PaginaPA: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}
