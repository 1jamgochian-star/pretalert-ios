import SwiftUI
import UserNotifications

/// 12-07: notificări push (APNs) pentru alertele de preț.
/// Fluxul: pagina pretalert.ro (push.js) cere „push” prin `window.webkit.messageHandlers.pa` → permisiunea iOS →
/// tokenul de la Apple → îl trimitem serverului din pagină (`/api/push/ios-token`, cu sesiunea omului, ca
/// dispozitivul să fie legat de cont). Atingerea notificării deschide `url` din payload în tab-ul „Acasă”.
@MainActor final class Notificari: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = Notificari()

    /// Tokenul APNs (hex), după `registerForRemoteNotifications`.
    @Published private(set) var token: String?

    /// TestFlight și App Store folosesc serverul de producție Apple; doar build-urile Debug din Xcode, sandbox.
    #if DEBUG
    let mediu = "sandbox"
    #else
    let mediu = "production"
    #endif

    /// Setat de Radacina; o notificare atinsă înainte (pornire la rece) așteaptă în `deDeschis`.
    var deschide: ((String) -> Void)? { didSet { if let u = deDeschis, let d = deschide { deDeschis = nil; d(u) } } }
    private var deDeschis: String?

    func porneste() {
        UNUserNotificationCenter.current().delegate = self
        // permisiunea dată deja ⇒ cerem tokenul la fiecare pornire (Apple îl poate schimba)
        UNUserNotificationCenter.current().getNotificationSettings { s in
            guard s.authorizationStatus == .authorized || s.authorizationStatus == .provisional else { return }
            Task { @MainActor in UIApplication.shared.registerForRemoteNotifications() }
        }
    }

    /// Starea pentru pagină: granted / denied / default.
    func stare(_ gata: @escaping (String) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { s in
            let v: String
            switch s.authorizationStatus {
            case .authorized, .provisional, .ephemeral: v = "granted"
            case .denied: v = "denied"
            default: v = "default"
            }
            Task { @MainActor in gata(v) }
        }
    }

    /// Cere permisiunea (o singură dată afișată de iOS) și, dacă e dată, tokenul.
    func cere(_ gata: @escaping (String) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
            Task { @MainActor in
                if ok { UIApplication.shared.registerForRemoteNotifications() }
                self.stare(gata)
            }
        }
    }

    func primitToken(_ date: Data) {
        token = date.map { String(format: "%02x", $0) }.joined()
    }

    // aplicația deschisă: notificarea apare oricum (banner + sunet)
    nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification,
                                            withCompletionHandler h: @escaping (UNNotificationPresentationOptions) -> Void) {
        h([.banner, .sound, .list])
    }

    nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse,
                                            withCompletionHandler h: @escaping () -> Void) {
        let cale = r.notification.request.content.userInfo["url"] as? String
        Task { @MainActor in
            // alerta principala trimite https://pretalert.ro/r/alerta/<token>, alerte_alt_magazin o cale /produs/...
            let u: String? = cale.flatMap { c in
                if c.hasPrefix("/") { return API.site + c }
                if let h = URL(string: c)?.host, h == "pretalert.ro" || h.hasSuffix(".pretalert.ro") { return c }
                return nil
            }
            if let u {
                if let d = self.deschide { d(u) } else { self.deDeschis = u }
            }
            h()
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ a: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // sincron: delegatul trebuie setat înainte să se termine lansarea, altfel atingerea unei notificări
        // care a pornit aplicația (pornire la rece) se pierde
        MainActor.assumeIsolated { Notificari.shared.porneste() }
        return true
    }

    func application(_ a: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken t: Data) {
        Task { @MainActor in Notificari.shared.primitToken(t) }
    }

    func application(_ a: UIApplication, didFailToRegisterForRemoteNotificationsWithError e: Error) {
        print("[push] înregistrare eșuată: \(e.localizedDescription)")
    }
}

/// 12-09 (user): permisiunea se cerea doar din pagină (/profil, după alertă) ⇒ puțini o găseau.
/// La prima deschidere arătăm un ecran nativ cu motivul, apoi întrebarea iOS. închis fără răspuns ⇒ încă o dată după 3 zile, apoi deloc
/// (iOS arată întrebarea sistemului o singură dată; un „Nu” acolo se poate schimba doar din Setări).
struct IntrebarePush: ViewModifier {
    @AppStorage("pushIntrebari") private var intrebari = 0
    @AppStorage("pushUltimaIntrebare") private var ultima = 0.0
    @State private var arata = false

    func body(content: Content) -> some View {
        content
            .task {
                // capturile din CI pornesc cu -tab/-deschide/-panouDeschis: fără ecranul ăsta peste ele
                let a = ProcessInfo.processInfo.arguments
                guard !a.contains(where: { ["-tab", "-deschide", "-panouDeschis"].contains($0) }) else { return }
                guard intrebari < 2, Date().timeIntervalSince1970 - ultima > 3 * 86400 else { return }
                try? await Task.sleep(for: .seconds(2))   // întâi se vede aplicația, nu un ecran peste ecranul de pornire
                Notificari.shared.stare { v in if v == "default" { arata = true } }
            }
            .sheet(isPresented: $arata) {
                // Apple 5.1.1: ecranul dinaintea întrebării iOS NU are buton de ieșire („Mai târziu”) ⇒ un singur „Continuă”;
                // refuzul se face în întrebarea iOS. Swipe-ul în jos rămâne (închis fără răspuns ⇒ încă o dată după 3 zile).
                ScrollView {
                    VStack(spacing: 18) {
                        Image(systemName: "bell.badge.fill")
                            .font(.system(size: 56)).foregroundStyle(Color(hex: "#F97316"))
                            .padding(.top, 28)
                        Text("Află primul când scade prețul")
                            .font(.title2.bold()).multilineTextAlignment(.center)
                        Text("Îți trimitem o notificare când produsul pe care îl urmărești ajunge la prețul dorit. Poți opri oricând din Setări.")
                            .font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 24)
                }
                .safeAreaInset(edge: .bottom) {
                    Button {
                        marcheaza()
                        Notificari.shared.cere { _ in arata = false; Task { @MainActor in Masurare.cere() } }   // 12-19: apoi întrebarea Meta/ATT (Masurare.swift)
                    } label: {
                        Text("Continuă").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent).tint(Color(hex: "#F97316"))
                    .padding(.horizontal, 24).padding(.bottom, 16)
                }
                .presentationDetents([.medium, .large])
                .onDisappear { marcheaza() }
            }
    }

    private func marcheaza() {
        // o singură numărare pe afișare (butonul + onDisappear)
        if Date().timeIntervalSince1970 - ultima > 60 { intrebari += 1 }
        ultima = Date().timeIntervalSince1970
    }
}
