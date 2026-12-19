import AppTrackingTransparency
import FacebookCore
import UIKit

/// 12-19 (user: „da trimite si la apple”): măsurarea reclamelor Meta (instalări din campanii), ca pe Android 1.2.11.
/// Kitul Meta pornește DOAR dacă omul permite în întrebarea iOS „App Tracking Transparency”.
/// Până atunci (și la „Nu permite”) nu se inițializează nimic din kit și nu se trimite nimic la Meta.
/// Info.plist: FacebookAutoLogAppEventsEnabled / FacebookAdvertiserIDCollectionEnabled = false (pornite aici, după acord).
@MainActor enum Masurare {
    private static var pornit = false

    /// La fiecare pornire: dacă acordul există deja, pornește kitul.
    static func laPornire() {
        if ATTrackingManager.trackingAuthorizationStatus == .authorized { porneste() }
    }

    /// Întrebarea iOS (o singură dată afișată de sistem). Se cere după întrebarea de notificări, nu peste ea.
    static func cere() {
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { laPornire(); return }
        // capturile din CI: fără întrebări peste ecran
        let a = ProcessInfo.processInfo.arguments
        guard !a.contains(where: { ["-tab", "-deschide", "-panouDeschis"].contains($0) }) else { return }
        Task {
            try? await Task.sleep(for: .seconds(1))   // iOS ignoră cererea dacă aplicația nu e încă activă
            let s = await ATTrackingManager.requestTrackingAuthorization()
            if s == .authorized { porneste() }
        }
    }

    private static func porneste() {
        guard !pornit else { return }
        pornit = true
        Settings.shared.isAdvertiserIDCollectionEnabled = true
        Settings.shared.isAutoLogAppEventsEnabled = true
        ApplicationDelegate.shared.initializeSDK()
        AppEvents.shared.activateApp()
    }
}
