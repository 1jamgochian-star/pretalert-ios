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
