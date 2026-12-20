import AppTrackingTransparency
import FacebookCore
import UIKit

/// Măsurarea reclamelor Meta (instalări din campanii), ca pe Android 1.2.11.
/// 12-20 (1.5): kitul pornește la FIECARE lansare (Meta măsoară instalările agregat, fără IDFA — altfel
/// nu vede kitul iOS și blochează reclamele iOS). Identificatorul de reclame (IDFA) se trimite DOAR după
/// „Permite” în întrebarea ATT. Info.plist: AutoLog / AdvertiserIDCollection = false, pornite aici.
@MainActor enum Masurare {
    private static var pornit = false

    /// La fiecare pornire.
    static func laPornire() {
        porneste()
    }

    /// Întrebarea iOS (o singură dată afișată de sistem). Se cere după întrebarea de notificări, nu peste ea.
    static func cere() {
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { laPornire(); return }
        // capturile din CI: fără întrebări peste ecran
        let a = ProcessInfo.processInfo.arguments
        guard !a.contains(where: { ["-tab", "-deschide", "-panouDeschis"].contains($0) }) else { return }
        Task {
            try? await Task.sleep(for: .seconds(1))   // iOS ignoră cererea dacă aplicația nu e încă activă
            if await ATTrackingManager.requestTrackingAuthorization() == .authorized {
                Settings.shared.isAdvertiserIDCollectionEnabled = true
            }
        }
    }

    private static func porneste() {
        guard !pornit else { return }
        pornit = true
        Settings.shared.isAdvertiserIDCollectionEnabled = ATTrackingManager.trackingAuthorizationStatus == .authorized
        Settings.shared.isAutoLogAppEventsEnabled = true
        ApplicationDelegate.shared.initializeSDK()
        AppEvents.shared.activateApp()
    }
}
