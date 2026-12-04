import Foundation
import WebKit

/// Aceleași endpointuri ca aplicația Android (/api/app/magazine, /api/ext/lookup). Fără cookie: cererile de date nu țin de cont.
enum API {
    static let site = "https://pretalert.ro"

    static func get(_ path: String, _ query: [URLQueryItem] = []) async throws -> Data {
        var c = URLComponents(string: site + path)!
        if !query.isEmpty { c.queryItems = query }
        var r = URLRequest(url: c.url!, timeoutInterval: 15)
        r.httpShouldHandleCookies = false
        r.setValue("ios", forHTTPHeaderField: "X-PA-App")
        // Regula geo din Cloudflare lasă aplicațiile să treacă după cookie-ul pa_app=1 (recenzorii Apple sunt în afara UE)
        r.setValue("pa_app=1", forHTTPHeaderField: "Cookie")
        let (d, resp) = try await URLSession.shared.data(for: r)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return d
    }

    static func magazine() async -> [Magazin] {
        if let d = try? await get("/api/app/magazine"), let l = try? JSONDecoder().decode(ListaMagazine.self, from: d), !l.magazine.isEmpty {
            UserDefaults.standard.set(d, forKey: "magazine_cache")
            return l.magazine
        }
        if let d = UserDefaults.standard.data(forKey: "magazine_cache"), let l = try? JSONDecoder().decode(ListaMagazine.self, from: d) {
            return l.magazine
        }
        return Magazin.rezerva
    }

    @MainActor private static var cache: [String: (Date, Lookup)] = [:]

    /// nil = fără rețea / server indisponibil (nu arătăm nimic fals)
    @MainActor static func lookup(_ url: String) async -> Lookup? {
        if let (t, l) = cache[url], Date().timeIntervalSince(t) < 600 { return l }
        guard let d = try? await get("/api/ext/lookup", [URLQueryItem(name: "url", value: url)]) else { return nil }
        let s = String(decoding: d, as: UTF8.self)
            .replacingOccurrences(of: "utm_source=extensie&utm_medium=browser", with: "utm_source=app_ios&utm_medium=app")
        guard let l = try? JSONDecoder().decode(Lookup.self, from: Data(s.utf8)) else { return nil }
        if cache.count > 200 { cache.removeAll() }
        cache[url] = (Date(), l)
        return l
    }
}

struct ListaMagazine: Decodable { let magazine: [Magazin] }

/// Navigarea în aplicație e limitată (App Store: „unrestricted web access” = No ⇒ rating 4+): un link APĂSAT spre un
/// domeniu care nu e pretalert.ro, un magazin din listă sau o rețea de afiliere se deschide în Safari.
/// Redirecționările (plată, 3-D Secure, login la magazin) rămân în aplicație — nu sunt navigare liberă.
enum Domenii {
    static let extra = ["pretalert.ro", "2performant.com", "profitshare.ro", "l.profitshare.ro"]
    static var permise: [String] {
        let d = UserDefaults.standard.data(forKey: "magazine_cache")
            .flatMap { try? JSONDecoder().decode(ListaMagazine.self, from: $0) }?.magazine ?? Magazin.rezerva
        return extra + d.flatMap { $0.domenii }
    }
    static func permis(_ u: URL) -> Bool {
        guard let h = u.host?.lowercased() else { return true }
        return permise.contains { h == $0 || h.hasSuffix("." + $0) }
    }
    /// true = deschide în Safari (link apăsat de om, în pagina principală, spre un domeniu nepermis)
    static func spreSafari(_ a: WKNavigationAction) -> Bool {
        guard a.navigationType == .linkActivated, a.targetFrame?.isMainFrame ?? true, let u = a.request.url,
              ["http", "https"].contains(u.scheme ?? "") else { return false }
        return !permis(u)
    }
}

struct Magazin: Decodable, Identifiable, Hashable {
    let nume: String
    let slug: String
    let start: String
    let domenii: [String]
    let culoare: String?
    let logo: String?
    var id: String { slug }

    static let rezerva: [Magazin] = [
        Magazin(nume: "eMAG", slug: "emag", start: "https://www.emag.ro/", domenii: ["emag.ro"], culoare: "#1D4ED8", logo: nil),
        Magazin(nume: "Altex", slug: "altex", start: "https://altex.ro/", domenii: ["altex.ro"], culoare: "#E11D48", logo: nil),
        Magazin(nume: "Flanco", slug: "flanco", start: "https://www.flanco.ro/", domenii: ["flanco.ro"], culoare: "#0EA5E9", logo: nil),
    ]
}

struct Lookup: Decodable {
    let found: Bool
    let nume: String?
    let magazin: String?
    let pret: Double?
    let min: Double?
    let min_data: String?
    let max: Double?
    let max_data: String?
    let zile: Int?
    let verdict: String?
    let verdict_culoare: String?
    let badge: String?
    let actualizat: String?
    let url: String?
    let url_alerta: String?
    let alternative: [Alternativa]?
    let grafic: [Punct]?
}

struct Alternativa: Decodable, Identifiable {
    let magazin: String?
    let pret: Double?
    let url: String?
    let pagina: String?
    var id: String { (url ?? pagina ?? "") + (magazin ?? "") }
}

struct Punct: Decodable, Identifiable {
    let zi: Date
    let pret: Double
    var id: Date { zi }

    static let fmt: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX"); return f
    }()

    init(from d: Decoder) throws {
        var c = try d.unkeyedContainer()
        let s = try c.decode(String.self)
        zi = Punct.fmt.date(from: String(s.prefix(10))) ?? .distantPast
        pret = (try? c.decode(Double.self)) ?? 0
    }
}

enum Format {
    static let nr: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "ro_RO"); f.numberStyle = .decimal
        f.minimumFractionDigits = 2; f.maximumFractionDigits = 2
        return f
    }()
    static func lei(_ v: Double?) -> String {
        guard let v else { return "—" }
        return (nr.string(from: NSNumber(value: v)) ?? String(format: "%.2f", v)) + " lei"
    }
    static func zi(_ s: String?) -> String {
        guard let s, let d = Punct.fmt.date(from: String(s.prefix(10))) else { return "" }
        let f = DateFormatter(); f.locale = Locale(identifier: "ro_RO"); f.dateFormat = "d MMM yyyy"
        return f.string(from: d)
    }
}
