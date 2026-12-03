import SwiftUI
import Charts

/// Panoul de sub pagina magazinului. Verdictul se calculează din min/max/alternative (datele noastre),
/// nu din eticheta `badge`, ca să nu afișăm nimic care contrazice cifrele.
struct PanouPret: View {
    let info: Lookup
    let pretPagina: Double?
    @Binding var deschis: Bool
    let deschide: (URL) -> Void
    @Environment(\.openURL) private var openURL

    private var pret: Double? { pretPagina ?? info.pret }

    private var maiIeftine: [Alternativa] {
        guard let p = pret else { return [] }
        return (info.alternative ?? []).filter { ($0.pret ?? .infinity) < p }.sorted { ($0.pret ?? 0) < ($1.pret ?? 0) }
    }

    private var verdict: (String, Color) {
        if let a = maiIeftine.first, let p = pret, let ap = a.pret {
            return ("Cu \(Format.lei(p - ap)) mai ieftin la \(numeMagazin(a.magazin))", .red)
        }
        if let p = pret, let m = info.min, m > 0 {
            if p <= m * 1.005 {
                let z = info.zile ?? 0
                return (z > 0 ? "La minimul din ultimele \(z) de zile" : "La minimul înregistrat", .green)
            }
            let pct = Int(((p - m) / m * 100).rounded())
            if pct >= 1 {
                return ("Cu \(pct)% peste minim (\(Format.lei(m)), \(Format.zi(info.min_data)))", pct >= 10 ? .red : .orange)
            }
        }
        return (info.verdict ?? "Preț monitorizat", .secondary)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.snappy) { deschis.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chart.line.uptrend.xyaxis").foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(deschis ? "Istoricul prețului" : "Vezi istoricul prețului").font(.subheadline.bold())
                        Text(verdict.0).font(.caption.weight(.semibold)).foregroundStyle(verdict.1).lineLimit(2)
                    }
                    Spacer()
                    Image(systemName: deschis ? "chevron.down" : "chevron.up").foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if deschis { detalii }
        }
        .padding(14)
        .background(.regularMaterial)
        .overlay(alignment: .top) { Divider() }
    }

    @ViewBuilder private var detalii: some View {
        HStack(spacing: 8) {
            stat("ACUM", Format.lei(pret), pretPagina != nil ? "pe pagină" : (info.actualizat ?? ""), .primary)
            stat("MINIM", Format.lei(info.min), Format.zi(info.min_data), .green)
            stat("MAXIM", Format.lei(info.max), Format.zi(info.max_data), .red)
        }
        let g = (info.grafic ?? []).filter { $0.pret > 0 && $0.zi > Date.distantPast }
        if g.count > 1 {
            Chart {
                ForEach(g) { p in
                    LineMark(x: .value("Zi", p.zi), y: .value("Preț", p.pret))
                        .interpolationMethod(.stepEnd)
                        .foregroundStyle(.orange)
                }
                if let m = info.min {
                    RuleMark(y: .value("Minim", m))
                        .foregroundStyle(.green.opacity(0.7))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(height: 130)
        }
        if let z = info.zile, z > 0 {
            Text("Prețul e urmărit de \(z) de zile").font(.caption).foregroundStyle(.secondary)
        }
        ForEach(maiIeftine.prefix(3)) { a in
            Button {
                if let s = a.url ?? a.pagina, let u = URL(string: s) { openURL(u) }
            } label: {
                HStack {
                    Text(numeMagazin(a.magazin)).font(.subheadline)
                    Spacer()
                    Text(Format.lei(a.pret)).font(.subheadline.bold()).foregroundStyle(.green)
                    Image(systemName: "arrow.up.right.square").foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
        }
        HStack(spacing: 10) {
            Button {
                if let s = info.url_alerta, let u = URL(string: s) { deschide(u) }
            } label: {
                Label("Alertă de preț", systemImage: "bell.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            Button {
                if let s = info.url, let u = URL(string: s) { deschide(u) }
            } label: {
                Text("Istoric complet").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
    }

    private func stat(_ t: String, _ v: String, _ sub: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(t).font(.caption2.bold()).foregroundStyle(.secondary)
            Text(v).font(.footnote.bold()).foregroundStyle(c).minimumScaleFactor(0.7).lineLimit(1)
            Text(sub).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(.secondarySystemBackground)))
    }

    private func numeMagazin(_ s: String?) -> String {
        guard let s, !s.isEmpty else { return "alt magazin" }
        return s.prefix(1).uppercased() + s.dropFirst()
    }
}
