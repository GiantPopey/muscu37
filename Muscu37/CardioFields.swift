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
    /// Calories estimées si la case reste vide (elles vont dans Santé, jamais dans les records)
    var estimation: Double?
    @State private var open = false

    var body: some View {
        if foldable && !open {
            if let p = arrete { duree(p).padding(.horizontal, 14).card() }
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
        VStack(spacing: 0) {
            if let p = arrete { duree(p) }
            if let p = planned { field(L("Durée"), $data.mins, p, unit: "min", id: "minutes", format: IntegerFormatStyle<Int>()) }
            field(L("Calories"), $data.kcal, last?.kcal, vide: estimation.map { "≈ \(Int($0))" }, unit: "kcal", id: "kcal", format: IntegerFormatStyle<Int>())
            field(fractionne ? L("Résistance minutes fortes") : L("Résistance"), resist(0), last?.resist?.first, unit: L("niv."), id: "resistance", format: IntegerFormatStyle<Int>())
            if fractionne { field(L("Résistance minutes faciles"), resist(1), last?.resist?.dropFirst().first, unit: L("niv."), id: "resistance-facile", format: IntegerFormatStyle<Int>()) }
            field(L("Distance"), $data.km, last?.km, unit: "km", id: "km", format: FloatingPointFormatStyle<Double>().precision(.fractionLength(0...1)), pad: .decimalPad)
            if let e = estimation {
                Text("Laisse vide : \(Int(e)) kcal estimées iront dans Santé. Écris celles du vélo si tu les as.")
                    .font(.caption).foregroundStyle(T.sub).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8).accessibilityIdentifier("calories-estimees")
            }
            Text(planned == nil ? L("Facultatif · en gris, la dernière fois") : L("Durée : celle prévue si tu la laisses vide · le reste est facultatif"))
                .font(.caption).foregroundStyle(T.sub)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
        }
        .padding(.horizontal, 14).card()
    }

    /// Résistance forte (0) ou facile (1), rangée dans un seul tableau
    private func resist(_ i: Int) -> Binding<Int?> {
        Binding(get: { data.resist.flatMap { i < $0.count && $0[i] > 0 ? $0[i] : nil } },
                set: { v in var r = data.resist ?? []; while r.count <= i { r.append(0) }; r[i] = v ?? 0; data.resist = r })
    }

    private func field<F: ParseableFormatStyle>(_ title: String, _ v: Binding<F.FormatInput?>, _ last: F.FormatInput?, vide: String? = nil, unit: String, id: String,
                                                format: F, pad: UIKeyboardType = .numberPad) -> some View where F.FormatOutput == String {
        HStack {
            Text(title).font(.subheadline)
            Spacer()
            TextField(vide ?? last.map { format.format($0) } ?? "–", value: v, format: format)
                .keyboardType(pad).multilineTextAlignment(.trailing)
                .font(.body.monospacedDigit().weight(.semibold))
                .frame(width: 58)
                .padding(.vertical, 6).padding(.horizontal, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(T.bg))
                .accessibilityLabel(Text(title))
                .accessibilityIdentifier(id)
            Text(unit).font(.caption).foregroundStyle(T.sub).fixedSize().frame(minWidth: 30, alignment: .leading)
        }
        .padding(.vertical, 8)
    }
}
