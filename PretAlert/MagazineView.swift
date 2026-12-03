import SwiftUI

struct Deschidere: Identifiable {
    let magazin: Magazin
    let url: URL
    var id: String { url.absoluteString }
}

struct MagazineView: View {
    @State private var lista: [Magazin] = []
    @State private var cauta = ""
    @State private var deschis: Deschidere? = nil
    @State private var lansareFolosita = false
    private let col = [GridItem(.adaptive(minimum: 100), spacing: 12)]

    private var filtrate: [Magazin] {
        cauta.isEmpty ? lista : lista.filter { $0.nume.localizedCaseInsensitiveContains(cauta) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                Text("Cumpără ca de obicei, direct din magazin. Pe pagina produsului îți arătăm istoricul prețului și dacă e mai ieftin în altă parte.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                if lista.isEmpty {
                    ProgressView().padding(40)
                }
                LazyVGrid(columns: col, spacing: 12) {
                    ForEach(filtrate) { m in
                        Button {
                            if let u = URL(string: m.start) { deschis = Deschidere(magazin: m, url: u) }
                        } label: { Card(m: m) }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            .navigationTitle("Magazine (\(lista.count))")
            .searchable(text: $cauta, prompt: "Caută magazin")
            .task {
                if lista.isEmpty {
                    lista = await API.magazine()
                    deschideDinLansare()
                }
            }
            .fullScreenCover(item: $deschis) { d in
                MagazinBrowser(magazin: d.magazin, start: d.url)
            }
        }
    }

    private func deschideDinLansare() {
        guard !lansareFolosita, let s = UserDefaults.standard.string(forKey: "deschide"),
              let u = URL(string: s), let h = u.host else { return }
        lansareFolosita = true
        let m = lista.first { mg in mg.domenii.contains { h.hasSuffix($0) } }
            ?? Magazin(nume: h, slug: h, start: s, domenii: [h], culoare: nil, logo: nil)
        deschis = Deschidere(magazin: m, url: u)
    }
}

struct Card: View {
    let m: Magazin

    var body: some View {
        VStack(spacing: 8) {
            AsyncImage(url: URL(string: m.logo ?? "")) { i in
                i.resizable().scaledToFit()
            } placeholder: {
                Text(String(m.nume.prefix(1)))
                    .font(.title.bold())
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(hex: m.culoare))
            }
            .frame(height: 44)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            Text(m.nume)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(.secondarySystemBackground)))
    }
}
