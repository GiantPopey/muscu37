import SwiftUI

// MARK: Données du vélo

/// Valeurs facultatives du vélo, communes au résultat noté (ExRes) et à la séance enregistrée (Entry)
protocol CardioData {
    var kcal: Int? { get set }
    var resist: [Int]? { get set }
    var mins: Int? { get set }
    var km: Double? { get set }
}

extension Entry: CardioData {}

extension ExRes: CardioData {}

extension CardioData {
    /// Copie bornée (mêmes limites qu'à l'import) ; les calories ou la distance demandent l'accès à Santé s'il manque
    @MainActor func copyCardio<T: CardioData>(to t: inout T) {
        t.kcal = kcal.flatMap { (1...5000).contains($0) ? $0 : nil }
        t.resist = resist.flatMap { r in r.allSatisfy { $0 == 0 } ? nil : r.map { min(max($0, 0), 100) } }
        t.mins = mins.flatMap { (1...300).contains($0) ? $0 : nil }
        t.km = km.flatMap { $0 > 0 && $0 <= 500 ? $0 : nil }
        if (t.kcal != nil || t.km != nil) && Sante.enabled { Task { _ = await Sante.shared.requestAccess() } }
    }
}

/// Champs du vélo au style des cases de charge : la dernière valeur en gris ; durée seulement si on la demande
struct CardioFields<D: CardioData>: View {
    @Binding var data: D
    let fractionne: Bool
    let last: Entry?
    /// Minutes prévues, proposées quand le vélo est noté sans le coach (nil : pas de durée à saisir)
    var planned: Int? = nil
    /// Fin d'étape : repliés derrière une ligne, pour ne pas faire un questionnaire
    var foldable = false
    /// Vélo arrêté avant la fin : la durée reste visible, sur ce nombre de minutes prévues
    var arrete: Int? = nil
    /// Vélo fini avec le coach : ses minutes, à lire
    var faite: Int? = nil
    /// Calories estimées si la case reste vide (elles vont dans Santé, jamais dans les records)
    var estimation: Double?
    @State private var open = false

    var body: some View {
        if foldable && !open {
            if let p = arrete { duree(p).padding(.horizontal, 18).card() }
            Button { withAnimation(.snappy) { open = true } } label: {
                Label("Ajouter mes chiffres (facultatif)", systemImage: "plus.circle")
                    .font(.subheadline.bold()).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .foregroundStyle(T.accent)
            .accessibilityIdentifier("ajouter-chiffres")
        } else { fields }
    }

    private func duree(_ p: Int) -> some View {
        field(L("Durée"), $data.mins, p, unit: String(localized: "min sur \(p)"), id: "minutes", format: IntegerFormatStyle<Int>())
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(spacing: 0) {
                if let p = faite { fixe(p); trait }
                if let p = arrete { duree(p); trait }
                if let p = planned { field(L("Durée"), $data.mins, p, unit: "min", id: "minutes", format: IntegerFormatStyle<Int>()); trait }
                field(L("Distance"), $data.km, last?.km, unit: "km", id: "km", format: FloatingPointFormatStyle<Double>().precision(.fractionLength(0...1)), pad: .decimalPad)
                trait
                field(L("Calories"), $data.kcal, last?.kcal, vide: estimation.map { "≈ \(Int($0))" }, unit: "kcal", id: "kcal", format: IntegerFormatStyle<Int>())
                trait
                field(fractionne ? L("Résistance, forte") : L("Résistance"), resist(0), last?.resist?.first, unit: L("niv."), id: "resistance", format: IntegerFormatStyle<Int>())
                if fractionne {
                    trait
                    field(L("Résistance, facile"), resist(1), last?.resist?.dropFirst().first, unit: L("niv."), id: "resistance-facile", format: IntegerFormatStyle<Int>())
                }
            }
            .padding(.horizontal, 18).card()
            VStack(alignment: .leading, spacing: 4) {
                if planned != nil { Text("Durée : celle prévue si tu la laisses vide · le reste est facultatif") }
                if last != nil { Text(fractionne ? "En gris, ton dernier vélo fractionné." : "En gris, ton dernier vélo tranquille.") }
                if let e = estimation {
                    Text("Calories vides : environ \(Int(e)) kcal iront dans Santé.").accessibilityIdentifier("calories-estimees")
                }
            }
            .font(.footnote).foregroundStyle(T.sub).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
        }
    }

    private var trait: some View { Rectangle().fill(T.line).frame(height: 1) }

    private func fixe(_ p: Int) -> some View {
        HStack {
            Text("Durée").font(.callout.weight(.semibold)).foregroundStyle(T.ink)
            Spacer()
            Text("\(p)").font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(T.ink)
            unite("min")
        }
        .frame(minHeight: 54)
        .accessibilityElement(children: .combine)
    }
    private func unite(_ u: String) -> some View { Text(u).font(.subheadline).foregroundStyle(T.sub).fixedSize().frame(minWidth: 40, alignment: .trailing) }

    /// Résistance forte (0) ou facile (1), rangée dans un seul tableau
    private func resist(_ i: Int) -> Binding<Int?> {
        Binding(get: { data.resist.flatMap { i < $0.count && $0[i] > 0 ? $0[i] : nil } },
                set: { v in var r = data.resist ?? []; while r.count <= i { r.append(0) }; r[i] = v ?? 0; data.resist = r })
    }

    private func field<F: ParseableFormatStyle>(_ title: String, _ v: Binding<F.FormatInput?>, _ last: F.FormatInput?, vide: String? = nil, unit: String, id: String,
                                                format: F, pad: UIKeyboardType = .numberPad) -> some View where F.FormatOutput == String {
        HStack {
            Text(title).font(.callout.weight(.semibold)).foregroundStyle(T.ink).lineLimit(2).minimumScaleFactor(0.8)
            Spacer()
            TextField(title, value: v, format: format, prompt: Text(vide ?? last.map { format.format($0) } ?? "–").foregroundStyle(Color(hex: 0x8E8E93)))
                .keyboardType(pad).multilineTextAlignment(.trailing)
                .font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(T.ink)
                .frame(width: 92).frame(minHeight: 54)
                .accessibilityLabel(Text(title))
                .accessibilityIdentifier(id)
            unite(unit)
        }
    }
}
