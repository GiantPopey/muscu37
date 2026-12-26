import SwiftUI

/// Numéro de l'étape : coche verte une fois faite, plein rouge pour celle qui vient
struct NumeroEtape: View {
    let e: EtapeVue
    let prochaine: Bool
    var body: some View {
        ZStack {
            if e.finie {
                Circle().fill(e.etat == .enPartie ? T.partSoft : T.ok)
                Image(systemName: "checkmark").font(.system(size: 12, weight: .heavy)).foregroundStyle(e.etat == .enPartie ? T.part : .white)
            } else if e.etat == .nonFaite {
                Circle().fill(T.skipSoft)
                Image(systemName: "xmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(T.sub)
            } else {
                Circle().fill(prochaine ? T.accent : .clear)
                if !prochaine { Circle().strokeBorder(Color(hex: 0xCFCFCA), lineWidth: 2) }
                Text("\(e.id + 1)").font(.footnote.weight(.heavy)).foregroundStyle(prochaine ? .white : T.sub)
            }
        }
        .frame(width: 26, height: 26)
        .accessibilityHidden(true)
    }
}

/// « 3/20 » pendant l'étape, « En partie · 3/20 » une fois laissée
struct BadgeEtape: View {
    let e: EtapeVue
    var body: some View {
        if let t = texte {
            Text(t).font(.caption.weight(.heavy)).lineLimit(1).fixedSize()
                .foregroundStyle(e.etat == .enCours ? T.accent : T.part)
                .padding(.horizontal, 8).padding(.vertical, 2)
                .background(Capsule().fill(e.etat == .enCours ? T.accentSoft : T.partSoft))
        }
    }
    private var texte: String? {
        let n = e.total > 0 ? "\(e.faites)/\(e.total)" : nil
        switch e.etat {
        case .enCours: return n ?? L("En cours")
        case .enPartie: return e.reprenable && n != nil ? L("En partie") + " · " + (n ?? "") : L("En partie")
        default: return nil
        }
    }
}

/// Nom d'un exercice : le toucher montre ses muscles.
struct NomExercice: View {
    let ex: String
    var titre: String?
    var police: Font = .subheadline.weight(.semibold)
    var couleur = T.ink
    @State private var muscles = false
    var body: some View {
        Button { muscles = true } label: {
            Text(titre ?? P.name(ex)).font(police).foregroundStyle(couleur)
                .multilineTextAlignment(.leading)
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Affiche ses muscles"))
        .accessibilityIdentifier("nom-\(ex)")
        .sheet(isPresented: $muscles) { MuscleSheet(ex: ex).presentationDetents([.large]) }
    }
}

extension TodayView {
    /// « Les 6 étapes · Modifier », et le choix entre liste et plein écran
    func enTeteEtapes(_ a: Accueil) -> some View {
        HStack(spacing: 12) {
            Text(a.saved != nil ? L("Ce que tu as fait") : String(localized: "Les \(a.etapes.count) étapes")).font(.headline.weight(.heavy)).foregroundStyle(T.ink)
            Button("Modifier") { modifier(a) }.font(.subheadline.weight(.semibold))
                // Séance enregistrée : on corrige la séance, pas le programme par erreur
                .accessibilityIdentifier(a.saved != nil ? "seance-du-jour" : "Modifier")
            Spacer()
            ChoixVue(pleinEcran: $pleinEcran)
        }
    }

    func modifier(_ a: Accueil) { if let l = a.saved { editLog = l } else { showEditor = true } }

    func listeEtapes(_ a: Accueil, _ conseils: [Advice]) -> some View {
        VStack(spacing: 0) {
            ForEach(a.etapes) { e in
                rangee(e, a, conseils)
                if e.id != a.etapes.last?.id { Divider().padding(.leading, 52) }
            }
        }
        .card()
    }

    /// Une étape : toucher un nom montre ses muscles, le reste de la ligne ouvre l'étape
    private func rangee(_ e: EtapeVue, _ a: Accueil, _ conseils: [Advice]) -> some View {
        let calme = e.finie || e.etat == .nonFaite
        return ZStack {
            Button { ouvrir(e.id, a) } label: { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Étape \(e.id + 1)")).accessibilityValue(valeur(e, a))
                .accessibilityIdentifier("etape-\(e.id)")
            HStack(spacing: 12) {
                NumeroEtape(e: e, prochaine: e.id == a.prochaine).allowsHitTesting(false)
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(e.block.ex.enumerated()), id: \.element) { n, x in
                        let real = store.actual(x, a.draft)
                        HStack(spacing: 6) {
                            NomExercice(ex: real, titre: P.name(real, fmt: e.fmt), couleur: calme ? T.sub : T.ink).lineLimit(1).minimumScaleFactor(0.75)
                            Spacer(minLength: 4)
                            if n == 0, e.etat == .enCours || e.etat == .enPartie { BadgeEtape(e: e).allowsHitTesting(false) }
                            else { charge(x, real, e, a, conseils).allowsHitTesting(false) }
                        }
                    }
                    if e.block.kind == .cardio {
                        Text(P.subtitle(e.block, fmt: e.fmt)).font(.subheadline).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.8).allowsHitTesting(false)
                    }
                }
                Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(Color(hex: 0xA9A9AE)).allowsHitTesting(false).accessibilityHidden(true)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
        }
    }

    /// Charge de l'exercice ; en rouge avec une flèche quand elle est à revoir
    @ViewBuilder private func charge(_ x: String, _ real: String, _ e: EtapeVue, _ a: Accueil, _ conseils: [Advice]) -> some View {
        if e.block.kind != .cardio, !Store.bodyweight.contains(real) {
            let kg = a.draft.kg[x + "|" + e.fmt] ?? store.startKg(real, e.fmt)
            let c = conseils.first { $0.ex == x && $0.fmt == e.fmt }
            HStack(spacing: 3) {
                if let c { Image(systemName: c.to >= c.from ? "arrow.up" : "arrow.down").font(.caption.weight(.heavy)).accessibilityHidden(true) }
                Text((kg.map(nf) ?? "–") + " kg").font(.subheadline.weight(.semibold).monospacedDigit())
            }
            .foregroundStyle(c == nil ? T.sub : T.accent).fixedSize()
        }
    }

    private func valeur(_ e: EtapeVue, _ a: Accueil) -> String {
        let etat: String = switch e.etat {
        case .aFaire: L("À faire")
        case .enCours: L("En cours")
        case .enPartie: L("En partie")
        case .faite: L("Validé")
        case .nonFaite: L("Non fait")
        }
        return ([etat] + e.block.ex.map { P.name(store.actual($0, a.draft)) }).joined(separator: ", ")
    }

    /// Séance enregistrée : on la corrige ; sinon la page de l'étape
    func ouvrir(_ i: Int, _ a: Accueil) {
        if let l = a.saved { editLog = l } else { etape = EtapeOuverte(day: a.day.id, week: a.week, id: i) }
    }
}

struct EtapeOuverte: Identifiable, Equatable { var day: String, week: String, id: Int }

/// Page d'une étape : charges, résultats, tempo, retirer un exercice, lancer le coach
struct EtapeSheet: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    @Environment(\.dismiss) private var dismiss
    let cible: EtapeOuverte
    /// Appelé avant la fermeture : le coach s'ouvre une fois la page fermée
    let lancer: (Int) -> Void
    @State private var resultat: ResultTarget?

    var body: some View {
        let day = P.day(cible.day), blocks = day.blocks(cible.week)
        NavigationStack {
            ScrollView {
                if cible.id < blocks.count {
                    StepCard(index: cible.id, block: blocks[cible.id], day: day, week: cible.week, lancer: {
                        // Charge manquante : son champ s'entoure de rouge, la page reste ouverte
                        guard kgReady(store: store, ui: ui, day: day, week: cible.week, block: cible.id) else { return }
                        lancer(cible.id)
                        dismiss()
                    }, onResult: { resultat = ResultTarget(day: cible.day, week: cible.week, block: cible.id, ex: $0) })
                    .padding(16)
                }
            }
            .background(T.bg)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(Text("Étape \(cible.id + 1) sur \(blocks.count)"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fermer") { dismiss() }.accessibilityIdentifier("fermer-etape") }
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("OK") { hideKeyboard() } }
            }
            .sheet(item: $resultat) { ResultSheet(target: $0).environment(store).presentationDetents([.large]) }
            // Étape retirée : la page n'a plus rien à montrer
            .onChange(of: blocks.count) { dismiss() }
        }
    }
}

/// Plein écran ou liste : le même bouton double dans les deux vues, la vue affichée en blanc
struct ChoixVue: View {
    @Binding var pleinEcran: Bool

    var body: some View {
        HStack(spacing: 2) {
            vue("square", L("Plein écran"), choisie: pleinEcran, id: "vue-plein") { withAnimation(.snappy) { pleinEcran = true } }
            vue("line.3.horizontal", L("Liste"), choisie: !pleinEcran, id: "vue-liste") { withAnimation(.snappy) { pleinEcran = false } }
        }
        .padding(3).background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color(hex: 0xE6E6E1)))
    }

    private func vue(_ icone: String, _ nom: String, choisie: Bool, id: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icone).font(.system(size: 15, weight: .bold)).foregroundStyle(choisie ? T.accent : T.sub)
                .frame(width: 38, height: 30)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(choisie ? T.card : .clear))
                .contentShape(Rectangle().inset(by: -6))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nom)
        .accessibilityAddTraits(choisie ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}
