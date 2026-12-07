import SwiftUI

/// Tab-ul „Oferte”: /hot-deals într-un WKWebView separat (își păstrează pagina când schimbi tab-ul).
struct OferteTab: View {
    @EnvironmentObject var nav: Navigare

    var body: some View {
        SiteWeb(url: URL(string: API.site + "/hot-deals?source=ios")!, cerere: nav.cerereOferte)
            .background(Color(red: 0.04, green: 0.05, blue: 0.10).ignoresSafeArea(edges: .top))
    }
}

/// Tab-ul „Mai mult”: aceleași opțiuni ca meniul „Mai mult” din aplicația Android (bara site-ului),
/// fiecare deschisă într-o pagină cu „înapoi” nativ.
struct MaiMultView: View {
    @EnvironmentObject var nav: Navigare

    struct Optiune: Identifiable, Hashable {
        let titlu: String, subtitlu: String, icon: String, cale: String
        var id: String { cale }
    }

    static let principale: [Optiune] = [
        .init(titlu: "Scăderi de preț", subtitlu: "Reduceri reale, verificate", icon: "chart.line.downtrend.xyaxis", cale: "/scaderi"),
        .init(titlu: "Alertele mele", subtitlu: "Prețurile pe care le urmărești", icon: "bell", cale: "/alerte"),
        .init(titlu: "Contul meu", subtitlu: "Profil, favorite, ștergere cont", icon: "person.crop.circle", cale: "/profil"),
        .init(titlu: "Minime istorice", subtitlu: "Produse la cel mai mic preț", icon: "arrow.down.to.line", cale: "/minime-istorice"),
        .init(titlu: "Oferte de Crăciun", subtitlu: "Cadouri la preț bun", icon: "gift", cale: "/oferte-craciun"),
        .init(titlu: "Verifică un preț", subtitlu: "Caută un produs sau lipește linkul", icon: "magnifyingglass", cale: "/search"),
        .init(titlu: "Blog", subtitlu: "Ghiduri și analize de prețuri", icon: "newspaper", cale: "/blog"),
    ]
    static let despre: [Optiune] = [
        .init(titlu: "Despre PretAlert", subtitlu: "", icon: "info.circle", cale: "/despre"),
        .init(titlu: "Contact", subtitlu: "", icon: "envelope", cale: "/contact"),
        .init(titlu: "Termeni", subtitlu: "", icon: "doc.text", cale: "/terms"),
        .init(titlu: "Confidențialitate", subtitlu: "", icon: "hand.raised", cale: "/privacy"),
    ]

    var body: some View {
        NavigationStack(path: $nav.caleMaiMult) {
            List {
                Section { ForEach(Self.principale) { rand($0) } }
                Section("Informații") { ForEach(Self.despre) { rand($0) } }
            }
            .navigationTitle("Mai mult")
            .navigationDestination(for: Optiune.self) { o in
                SiteWeb(url: URL(string: API.site + o.cale + "?source=ios")!)
                    .navigationTitle(o.titlu)
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
    }

    private func rand(_ o: Optiune) -> some View {
        NavigationLink(value: o) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(o.titlu)
                    if !o.subtitlu.isEmpty { Text(o.subtitlu).font(.caption).foregroundStyle(.secondary) }
                }
            } icon: {
                Image(systemName: o.icon).foregroundStyle(Color(hex: "#F97316"))
            }
        }
    }
}
