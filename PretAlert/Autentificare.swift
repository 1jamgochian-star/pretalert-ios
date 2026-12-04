import AuthenticationServices
import CryptoKit
import UIKit

/// Logarea în aplicație. Google refuză autentificarea în WKWebView, așa că:
///  - Google: ASWebAuthenticationSession → serverul răspunde cu pretalertios://login?t=<jeton unic, 120 s>
///    → WKWebView-ul face POST /login/ios-jeton și primește sesiunea în propriul depozit de cookie-uri;
///  - Apple: „Sign in with Apple” nativ → POST /login/apple/ios cu id_token + nonce (verificate pe server).
/// Ambele întorc un URLRequest pe care îl încarcă WebView-ul care a cerut logarea.
final class Autentificare: NSObject {
    static let shared = Autentificare()

    private var nonce = ""
    private var gata: ((URLRequest) -> Void)?
    private var sesiune: ASWebAuthenticationSession?

    // MARK: Apple
    func apple(_ gata: @escaping (URLRequest) -> Void) {
        self.gata = gata
        nonce = Autentificare.nonceNou()
        let cerere = ASAuthorizationAppleIDProvider().createRequest()
        cerere.requestedScopes = [.fullName, .email]
        cerere.nonce = SHA256.hash(data: Data(nonce.utf8)).map { String(format: "%02x", $0) }.joined()
        let c = ASAuthorizationController(authorizationRequests: [cerere])
        c.delegate = self
        c.presentationContextProvider = self
        c.performRequests()
    }

    // MARK: Google
    func google(_ gata: @escaping (URLRequest) -> Void) {
        let s = ASWebAuthenticationSession(url: URL(string: API.site + "/login/google?ios=1")!,
                                           callbackURLScheme: "pretalertios") { url, _ in
            guard let url, let t = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "t" })?.value else { return }
            DispatchQueue.main.async { gata(Autentificare.post("/login/ios-jeton", ["t": t])) }
        }
        s.presentationContextProvider = self
        s.prefersEphemeralWebBrowserSession = true
        sesiune = s
        s.start()
    }

    static func post(_ cale: String, _ campuri: [String: String]) -> URLRequest {
        var r = URLRequest(url: URL(string: API.site + cale)!)
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var ok = CharacterSet.alphanumerics; ok.insert(charactersIn: "-._~")
        r.httpBody = campuri.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: ok) ?? "")" }
            .joined(separator: "&").data(using: .utf8)
        return r
    }

    private static func nonceNou() -> String {
        var b = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, b.count, &b)
        return b.map { String(format: "%02x", $0) }.joined()
    }

    fileprivate static var fereastra: ASPresentationAnchor {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? ASPresentationAnchor()
    }
}

extension Autentificare: ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding,
                         ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor { Self.fereastra }
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor { Self.fereastra }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization a: ASAuthorization) {
        guard let c = a.credential as? ASAuthorizationAppleIDCredential,
              let tok = c.identityToken.flatMap({ String(data: $0, encoding: .utf8) }) else { return }
        let nume = [c.fullName?.givenName, c.fullName?.familyName].compactMap { $0 }.joined(separator: " ")
        let r = Autentificare.post("/login/apple/ios", ["id_token": tok, "nonce": nonce, "nume": nume])
        DispatchQueue.main.async { self.gata?(r); self.gata = nil }
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        gata = nil   // anulat de utilizator: rămâne pe pagina de login
    }
}
