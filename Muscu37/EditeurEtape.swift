import SwiftUI

/// Une étape dans l'éditeur du programme : ses exercices, son type, sa semaine, et la roue qui l'ouvre
struct LigneEtape: View {
    let number: Int
    let block: Block
    let fmt: String
    /// Exercices retirés pour aujourd'hui seulement, barrés
    let retires: [String]
    let ouverte: Bool
    let onRegler: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            RondEtat(etat: .aFaire(number))
            VStack(alignment: .leading, spacing: 3) {
                ForEach(block.ex, id: \.self) { Text(P.name($0, fmt: fmt)).font(.subheadline.weight(.semibold)).foregroundStyle(T.ink) }
                ForEach(retires, id: \.self) { Text(P.name($0)).font(.subheadline.weight(.semibold)).strikethrough().foregroundStyle(T.sub) }
                HStack(spacing: 6) {
                    Text(type).font(.subheadline).foregroundStyle(T.sub)
                    if let w = block.week { Etiquette(w == "A" ? L("Semaine A") : L("Semaine B")) }
                }
                if block.only != nil {
                    Etiquette(block.base != nil ? L("Modifiée aujourd'hui") : L("Aujourd'hui seulement"), encre: T.accent, fond: T.accentSoft)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onRegler) {
                Image(systemName: ouverte ? "gearshape.fill" : "gearshape").font(.body.weight(.medium)).foregroundStyle(ouverte ? T.ink : Color(hex: 0x8E8E93))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("Régler l'étape \(number)")).accessibilityIdentifier("regler-\(number - 1)")
        }
        .padding(.vertical, 10).frame(minHeight: 70)
    }

    /// « Force 4×5 », « 3/7, 2 cycles », « Superset 3×12 »
    private var type: String {
        switch block.kind {
        case .heavy: P.fmtLabel(fmt)
        case .k37: L("3/7, 2 cycles")
        case .classic: (block.ex.count > 1 ? L("Superset") : L("Classique")) + " \(block.sets)×\(block.reps)"
        case .cardio: P.subtitle(block, fmt: "")
        }
    }
}

/// Réglages d'une étape : retirer, remettre ou ajouter un exercice, et son type
struct ReglageEtape: View {
    @Binding var block: Block
    let retires: [String]
    let onAdd: () -> Void
    let onMinus: (String) -> Void
    let onRemettre: (String) -> Void

    var body: some View {
        ForEach(block.ex, id: \.self) { x in
            ligne("minus.circle", Text("Retirer \(P.name(x))"), "retirer-\(x)") { onMinus(x) } nom: { Text(P.name(x, fmt: block.fractionne ? "cardioF" : "cardio")) }
        }
        ForEach(retires, id: \.self) { x in
            ligne("arrow.counterclockwise", Text("Remettre \(P.name(x))"), "remettre-\(x)") { onRemettre(x) } nom: { Text(P.name(x)).strikethrough().foregroundStyle(T.sub) }
        }
        // Pas de superset avec le vélo
        if block.ex.count < Edition.maxEx && block.kind != .cardio {
            Button(block.ex.isEmpty ? L("Choisir un exercice") : L("Ajouter un 2e exercice (superset)"), action: onAdd)
                .buttonStyle(.borderless).font(.callout.weight(.semibold)).foregroundStyle(T.ink).frame(minHeight: 44)
        }
        // Le cardio garde son type (minuteur, sans charge) ; on ne transforme pas une étape de musculation en cardio
        Group {
            if block.kind != .cardio {
                Picker("Type", selection: $block.kind) {
                    ForEach(Kind.allCases.filter { $0 != .cardio }) { k in Text(k.label).tag(k) }
                }
            } else if block.fractionne {
                Picker("Répétitions", selection: Binding(get: { block.intervals }, set: { block.sets = $0 })) {
                    ForEach([6, 8, 10], id: \.self) { n in Text("\(n) × (1 min fort, 1 min facile) · \(8 + 2 * n) min").tag(n) }
                }
            } else {
                Picker("Durée", selection: $block.reps) {
                    ForEach(["20", "40", "60"], id: \.self) { m in Text("\(m) min").tag(m) }
                }
            }
        }
        .pickerStyle(.menu).tint(T.sub).frame(minHeight: 44).accessibilityIdentifier("type-etape")
    }

    private func ligne(_ icone: String, _ voix: Text, _ id: String, _ action: @escaping () -> Void, @ViewBuilder nom: () -> some View) -> some View {
        HStack(spacing: 10) {
            Button(action: action) { Image(systemName: icone).font(.title3).foregroundStyle(T.sub).frame(width: 32, height: 44).contentShape(Rectangle()) }
                .buttonStyle(.borderless).accessibilityLabel(voix).accessibilityIdentifier(id)
            nom().font(.callout.weight(.semibold))
        }
    }
}
