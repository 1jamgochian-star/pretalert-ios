import SwiftUI
import VisionKit
import AVFoundation

/// În magazinul fizic: codul de bare de pe cutie → /produs-ean/<ean> (istoric + unde e mai ieftin).
struct ScannerView: View {
    @EnvironmentObject var nav: Navigare
    @Environment(\.openURL) private var openURL
    @State private var activ = false
    @State private var cod = ""
    @State private var acces = AVCaptureDevice.authorizationStatus(for: .video)

    // 12-04 (audit): `isAvailable` e false si INAINTE de prima intrebare de permisiune => la prima deschidere
    // aparea „Camera nu e disponibilă” si permisiunea nu se cerea niciodata. Permisiunea o cerem noi, la buton.
    private var suportat: Bool { DataScannerViewController.isSupported }
    private var refuzat: Bool { acces == .denied || acces == .restricted }

    private func porneste() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            acces = .authorized
            activ = DataScannerViewController.isAvailable
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { ok in
                DispatchQueue.main.async {
                    acces = AVCaptureDevice.authorizationStatus(for: .video)
                    activ = ok && DataScannerViewController.isAvailable
                }
            }
        default:
            acces = AVCaptureDevice.authorizationStatus(for: .video)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Text("Ești în magazin? Scanează codul de bare de pe cutie și vezi pe loc istoricul prețului și unde e mai ieftin online.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if !suportat {
                        ContentUnavailableView("Scanarea nu merge pe acest telefon", systemImage: "camera",
                                               description: Text("Poți scrie codul de bare mai jos."))
                    } else if refuzat {
                        ContentUnavailableView("Aplicația nu are acces la cameră", systemImage: "camera",
                                               description: Text("Permite accesul la cameră din Setări ca să scanezi codurile de bare."))
                        Button {
                            if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) }
                        } label: {
                            Label("Deschide Setările", systemImage: "gear").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.orange)
                        .controlSize(.large)
                    } else if activ {
                        Scanner { ean in
                            activ = false
                            deschide(ean)
                        }
                        .frame(height: 380)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    } else {
                        Button {
                            porneste()
                        } label: {
                            Label("Pornește camera", systemImage: "barcode.viewfinder").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.orange)
                        .controlSize(.large)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Sau scrie codul (cifrele de sub bare)").font(.footnote.bold())
                        HStack {
                            TextField("ex. 5949032902245", text: $cod)
                                .keyboardType(.numberPad)
                                .textFieldStyle(.roundedBorder)
                            Button("Caută") { deschide(cod) }
                                .buttonStyle(.bordered)
                                .disabled(cod.filter(\.isNumber).count < 8)
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Scanează")
            // revenit din Setari dupa ce a permis camera: starea se reciteste
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                acces = AVCaptureDevice.authorizationStatus(for: .video)
            }
        }
    }

    private func deschide(_ ean: String) {
        let c = ean.filter(\.isNumber)
        guard c.count >= 8 else { return }
        nav.deschideSite(API.site + "/produs-ean/" + c + "?utm_source=app_ios&utm_medium=scan")
    }
}

struct Scanner: UIViewControllerRepresentable {
    let gasit: (String) -> Void

    func makeCoordinator() -> C { C(gasit: gasit) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let v = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce])],
                                          qualityLevel: .balanced, isHighlightingEnabled: true)
        v.delegate = context.coordinator
        DispatchQueue.main.async { try? v.startScanning() }
        return v
    }

    func updateUIViewController(_ v: DataScannerViewController, context: Context) {}

    @MainActor final class C: NSObject, DataScannerViewControllerDelegate {
        let gasit: (String) -> Void
        var gata = false

        init(gasit: @escaping (String) -> Void) { self.gasit = gasit }

        func dataScanner(_ s: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !gata else { return }
            for i in items {
                if case .barcode(let b) = i, let v = b.payloadStringValue, v.count >= 8 {
                    gata = true
                    s.stopScanning()
                    gasit(v)
                    return
                }
            }
        }
    }
}
