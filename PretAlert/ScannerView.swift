import SwiftUI
import VisionKit

/// În magazinul fizic: codul de bare de pe cutie → /produs-ean/<ean> (istoric + unde e mai ieftin).
struct ScannerView: View {
    @EnvironmentObject var nav: Navigare
    @State private var activ = false
    @State private var cod = ""

    private var cameraOK: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Text("Ești în magazin? Scanează codul de bare de pe cutie și vezi pe loc istoricul prețului și unde e mai ieftin online.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if cameraOK {
                        if activ {
                            Scanner { ean in
                                activ = false
                                deschide(ean)
                            }
                            .frame(height: 380)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        } else {
                            Button {
                                activ = true
                            } label: {
                                Label("Pornește camera", systemImage: "barcode.viewfinder").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.orange)
                            .controlSize(.large)
                        }
                    } else {
                        ContentUnavailableView("Camera nu e disponibilă", systemImage: "camera",
                                               description: Text("Poți scrie codul de bare mai jos."))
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
