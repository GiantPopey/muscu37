import SwiftUI

/// Charge d'un exercice : « − » et « + » changent d'un cran, toucher le poids ouvre le clavier sur place
struct ChargeCapsule: View {
    @Environment(Store.self) private var store
    let x: String, fmt: String, day: String, week: String
    var fond = T.card
    /// Plus étroite, pour tenir à côté des ronds du plein écran
    var serree = false
    /// Dans le coach : la série automatique attend la fin de la saisie (sinon le repos remplace la page, et le texte est perdu)
    var coach: CoachEngine?
    /// Aucune charge connue : la case s'entoure de rouge
    var vide = false
    /// Augmente d'un : ouvre le clavier (bouton « Indique la charge »)
    var ouvrir = 0
    /// Le clavier s'ouvre ou se ferme
    var saisie: ((Bool) -> Void)?
    @State private var suspendue = false
    @State private var saisir = false
    @State private var texte = ""

    var body: some View {
        let kg = store.charge(x, fmt, day, week), v = kg.wrappedValue
        let real = store.actual(x, store.draft(day, week)), cran = P.step(real)
        HStack(spacing: 0) {
            bouton("minus", L("Diminuer la charge") + ", " + P.name(real)) { if let v { kg.wrappedValue = v - cran } }
                // Jamais 0 kg : la prochaine séance perdrait la dernière vraie charge
                .disabled((v ?? 0) <= cran).opacity((v ?? 0) <= cran ? 0.35 : 1).accessibilityIdentifier("charge-moins-\(x)")
            Button { texte = ""; saisir = true } label: {
                Text(v.map { nf($0) + " kg" } ?? "– kg").font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(T.ink)
                    .lineLimit(1).fixedSize().padding(.horizontal, serree ? 2 : 12).frame(minWidth: serree ? 66 : 88, minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityLabel(Text("Charge de \(P.name(real))")).accessibilityValue(v.map { nf($0) + " kg" } ?? "")
            .accessibilityHint(Text("Ouvre le clavier"))
            .accessibilityIdentifier("charge-\(x)")
            bouton("plus", L("Augmenter la charge") + ", " + P.name(real)) { kg.wrappedValue = (v ?? 0) + cran }
                .accessibilityIdentifier("charge-plus-\(x)")
        }
        .buttonStyle(Nu())
        .background(Capsule().fill(vide ? T.card : fond))
        .overlay(Capsule().strokeBorder(T.accent, lineWidth: vide ? 2.5 : 0))
        .onChange(of: ouvrir) { _, n in if n > 0 { texte = ""; saisir = true } }
        .onChange(of: saisir) { _, ouvert in
            saisie?(ouvert)
            guard let coach else { return }
            if ouvert, coach.autoWork, coach.paused == nil { coach.togglePause(); suspendue = true }
            if !ouvert, suspendue { suspendue = false; if coach.autoWork, coach.paused != nil { coach.togglePause() } }
        }
        .alert(P.name(real), isPresented: $saisir) {
            TextField(v.map { nf($0) } ?? "kg", text: $texte).keyboardType(.decimalPad)
            Button("OK") { if let n = Self.nombre(texte) { kg.wrappedValue = n } }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Nouvelle charge, en kg")
        }
    }

    /// « 22,5 » ou « 22.5 » ; nil si ce n'est pas une charge possible
    static func nombre(_ t: String) -> Double? { Double(t.replacingOccurrences(of: ",", with: ".")).flatMap(Store.clampKg) }

    private func bouton(_ icone: String, _ nom: String, _ action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); action() } label: {
            Image(systemName: icone).font(.headline.bold()).foregroundStyle(T.ink).frame(width: serree ? 36 : 46, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(nom)
    }
}
