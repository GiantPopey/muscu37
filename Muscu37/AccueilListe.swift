import SwiftUI

/// Numéro de l'étape : vert une fois faite, jaune en partie, gris non faite, plein rouge pour celle qui vient
struct NumeroEtape: View {
    let e: EtapeVue
    let prochaine: Bool
    var body: some View { RondEtat(etat: etat) }
    private var etat: RondEtat.Etat {
        if prochaine { return .suivante(e.id + 1) }
        return switch e.etat {
        case .faite: .fait
        case .enPartie: .partie
        case .nonFaite: .non
        case .aFaire, .enCours: .aFaire(e.id + 1)
        }
    }
}

/// « 3/20 » pendant l'étape, puis « En partie » ou « Non fait »
struct BadgeEtape: View {
    let e: EtapeVue
    static func visible(_ e: EtapeVue) -> Bool { [.enCours, .enPartie, .nonFaite].contains(e.etat) }
    var body: some View {
        switch e.etat {
        case .enCours: Etiquette(e.total > 0 ? "\(e.faites)/\(e.total)" : L("En cours"), encre: T.accent, fond: T.accentSoft)
        case .enPartie: Etiquette(L("En partie"), encre: T.part, fond: T.partSoft)
        case .nonFaite: Etiquette(L("Non fait"), encre: T.sub)
        case .aFaire, .faite: EmptyView()
        }
    }
}

/// Les séances dans l'ordre du programme (l'app propose la suivante, quel que soit le jour)
struct ChoixJour: View {
    let a: Accueil
    @Binding var dayId: String
    var body: some View {
        Picker("Jour", selection: $dayId) {
            ForEach(P.days) { d in Text((a.saved != nil && d.id == dayId ? "✓ " : "") + d.titleL).tag(d.id) }
        }
        .pickerStyle(.segmented)
    }
}

/// Nom d'un exercice : le toucher montre ses muscles.
struct NomExercice: View {
    let ex: String
    var titre: String?
    /// nil : dans la liste, la taille s'adapte pour tenir sur une ligne
    var police: Font?
    var couleur = T.ink
    @State private var muscles = false
    var body: some View {
        Button { muscles = true } label: {
            let t = Text(titre ?? P.name(ex)).foregroundStyle(couleur)
            Group {
                if let police { t.font(police) } else {
                    ViewThatFits(in: .horizontal) {
                        t.font(.subheadline.weight(.semibold)).lineLimit(1)
                        t.font(.footnote.weight(.semibold)).lineLimit(1)
                        t.font(.footnote.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .multilineTextAlignment(.leading)
        }
        .buttonStyle(Nu())
        .accessibilityHint(Text("Affiche ses muscles"))
        .accessibilityIdentifier("nom-\(ex)")
        .sheet(isPresented: $muscles) { MuscleSheet(ex: ex).presentationDetents([.large]) }
    }
}

extension TodayView {
    /// « Les 6 étapes · Modifier », et le choix entre liste et plein écran
    func enTeteEtapes(_ a: Accueil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(a.saved != nil ? L("Ce que tu as fait") : a.etapes.count == 1 ? L("1 étape") : String(localized: "Les \(a.etapes.count) étapes")).font(.title3.weight(.heavy)).foregroundStyle(T.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            Button { modifier(a) } label: { Text("Modifier").font(.subheadline.weight(.semibold)).foregroundStyle(T.sub).fixedSize().contentShape(Rectangle().inset(by: -12)) }
                .buttonStyle(Nu())
                // Séance enregistrée : on corrige la séance, pas le programme par erreur
                .accessibilityIdentifier(a.saved != nil ? "seance-du-jour" : "Modifier")
            Spacer(minLength: 4)
            ChoixVue(pleinEcran: $pleinEcran).alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 6 }
        }
    }

    func modifier(_ a: Accueil) { if let l = a.saved { editLog = l } else { showEditor = true } }

    func listeEtapes(_ a: Accueil, _ conseils: [Advice]) -> some View {
        questionsEtapes(a, VStack(spacing: 0) {
            ForEach(a.etapes, id: \.cle) { e in
                VStack(spacing: 0) {
                    rangee(e, a, conseils)
                    if e.id != a.etapes.last?.id {
                        Divider().padding(.horizontal, 14).opacity(rangeeGlissee == e.id || rangeeGlissee == e.id + 1 ? 0 : 1)
                    }
                }
                .zIndex(rangeeGlissee == e.id ? 1 : 0)
                // Retirée en glissant : elle finit son chemin vers la gauche
                .transition(rangeeGlissee == e.id ? .move(edge: .leading).combined(with: .opacity) : .opacity)
            }
        }
        .card())
    }

    /// Une étape : toucher un nom montre ses muscles, le reste de la ligne déplie l'étape (une seule à la fois)
    private func rangee(_ e: EtapeVue, _ a: Accueil, _ conseils: [Advice]) -> some View {
        let ouverte = depliee == e.id && a.saved == nil
        return VStack(spacing: 0) {
            // Pas pendant qu'une étape tourne dans le coach
            if a.saved == nil, a.coach == nil {
                Glissable(ouvert: Binding(get: { rangeeGlissee == e.id }, set: { rangeeGlissee = $0 ? e.id : nil }), tempo: nil, marge: 0,
                          ajouter: { rangeeGlissee = nil; ajoutApres = e }, retirer: { etapeRetiree = e }) { ligneEtape(e, a, conseils, ouverte) }
            } else { ligneEtape(e, a, conseils, ouverte) }
            if ouverte {
                DetailEtape(e: e, a: a, conseils: conseils, lancer: { launchCoach(store: store, ui: ui, day: a.day, week: a.week, block: e.id) },
                            onResult: { resultat = ResultTarget(day: a.day.id, week: a.week, block: e.id, ex: $0) })
                    .transition(.opacity)
            }
        }
        .clipShape(EnHauteur())
        // Repère du défilement, à part : la ligne garde son identité quand son numéro change
        .background { Color.clear.id("rangee-\(e.id)") }
    }

    private func ligneEtape(_ e: EtapeVue, _ a: Accueil, _ conseils: [Advice], _ ouverte: Bool) -> some View {
            ZStack {
                Button { ouvrir(e.id, a) } label: { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(Nu())
                    .accessibilityLabel(Text("Étape \(e.id + 1)")).accessibilityValue(valeur(e, a))
                    .accessibilityHint(a.saved != nil ? Text("Modifie la séance") : ouverte ? Text("Replie l'étape") : Text("Déplie l'étape"))
                    .accessibilityIdentifier("etape-\(e.id)")
                HStack(spacing: 12) {
                    numero(e, a)
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(e.block.ex, id: \.self) { x in
                            let real = store.actual(x, a.draft)
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                NomExercice(ex: real, titre: P.name(real, fmt: e.fmt), couleur: e.etat == .faite ? T.sub : T.ink)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                // Dépliée : la charge se règle dessous
                                if !ouverte, !BadgeEtape.visible(e) { charge(x, real, e, a, conseils).allowsHitTesting(false) }
                            }
                        }
                        if e.block.kind == .cardio {
                            Text(P.subtitle(e.block, fmt: e.fmt)).font(.subheadline).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.8).allowsHitTesting(false)
                        }
                        if e.block.base != nil, a.saved == nil { modifiee(e, a) }
                    }
                    BadgeEtape(e: e).allowsHitTesting(false)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(hex: 0xB4B4B9))
                        .rotationEffect(.degrees(ouverte ? 90 : 0)).allowsHitTesting(false).accessibilityHidden(true)
                }
                // Glissée, la ligne grandit : le nom des boutons tient dessous
                .padding(.horizontal, 14).padding(.vertical, rangeeGlissee == e.id ? 14 : 6)
                .animation(.snappy, value: rangeeGlissee)
                // Toute la ligne se touche ; les noms et le numéro gardent leur bouton
                .contentShape(Rectangle())
                .onTapGesture { ouvrir(e.id, a) }
            }
    }

    /// « Modifiée aujourd'hui · Remettre » : l'étape redevient celle du programme
    private func modifiee(_ e: EtapeVue, _ a: Accueil) -> some View {
        Button { aRemettre = e } label: {
            (Text("Modifiée aujourd'hui") + Text(verbatim: " · ") + Text("Remettre").bold().foregroundColor(T.ink))
                .font(.footnote).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.8).contentShape(Rectangle().inset(by: -8))
        }
        .buttonStyle(Nu()).disabled(a.coach != nil).accessibilityIdentifier("modifiee-\(e.id)")
    }

    /// Toucher le numéro coche l'étape et ouvre le ressenti ; le retoucher la décoche. En cours, il se comporte comme la ligne
    @ViewBuilder private func numero(_ e: EtapeVue, _ a: Accueil) -> some View {
        let n = NumeroEtape(e: e, prochaine: e.id == a.prochaine)
        if a.saved == nil, a.coach == nil, e.finie {
            Button { if a.draft.times.contains(where: { $0.b == e.id && !$0.warm }) { aDecocher = e } else { decocher(e, a) } } label: { n.contentShape(Rectangle().inset(by: -10)) }
                .buttonStyle(Nu())
                .accessibilityLabel(Text("Décocher l'étape \(e.id + 1)")).accessibilityIdentifier("decocher-\(e.id)")
        } else if a.saved != nil || e.finie || e.etat == .enCours { n.allowsHitTesting(false) } else {
            Button { hideKeyboard(); coche = FeelTarget(day: a.day.id, week: a.week, block: e.id) } label: { n.contentShape(Rectangle().inset(by: -10)) }
                .buttonStyle(Nu())
                .accessibilityLabel(Text("Cocher l'étape \(e.id + 1)")).accessibilityIdentifier("numero-\(e.id)")
        }
    }

    /// Étape cochée à la main : la même fête qu'après « Noter »
    func cochee(_ f: FeelTarget, xp: Int) {
        coche = nil
        Haptics.tap()
        let raison = xp > 0 ? nil : store.xpCapped() ? L("déjà 2 séances récompensées en 24 h") : L("étape cochée sans le coach")
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            ui.celebrate(.step(f.block, xp: xp, reason: raison, records: []))
        }
    }

    /// Charge de l'exercice ; à revoir : la nouvelle, en rouge avec une flèche
    @ViewBuilder private func charge(_ x: String, _ real: String, _ e: EtapeVue, _ a: Accueil, _ conseils: [Advice]) -> some View {
        if e.block.kind != .cardio, !Store.bodyweight.contains(real) {
            let c = conseils.first { $0.ex == x && $0.fmt == e.fmt }
            let kg = c?.to ?? a.draft.kg[x + "|" + e.fmt] ?? store.startKg(real, e.fmt)
            HStack(spacing: 3) {
                if let c { Image(systemName: c.to >= c.from ? "arrow.up" : "arrow.down").font(.caption.weight(.heavy)).accessibilityHidden(true) }
                Text((kg.map(nf) ?? "–") + " kg").font(.subheadline.weight(c == nil ? .medium : .bold).monospacedDigit())
            }
            .foregroundStyle(c == nil ? T.sub : T.accent).fixedSize()
            .accessibilityElement()
            .accessibilityLabel((kg.map(nf) ?? "–") + " kg" + (c == nil ? "" : ", " + L("charge conseillée")))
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

    /// Séance enregistrée : on la corrige ; sinon l'étape se déplie, ou se replie
    func ouvrir(_ i: Int, _ a: Accueil) {
        if let l = a.saved { editLog = l; return }
        hideKeyboard()
        withAnimation(.snappy) { depliee = depliee == i ? nil : i }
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
        .padding(3).background(Capsule().fill(Color(hex: 0xE6E7E2)))
    }

    private func vue(_ icone: String, _ nom: String, choisie: Bool, id: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icone).font(.system(size: 15, weight: .bold)).foregroundStyle(T.ink)
                .frame(width: 40, height: 30)
                .background(Capsule().fill(choisie ? T.card : .clear))
                .contentShape(Rectangle().inset(by: -6))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nom)
        .accessibilityAddTraits(choisie ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}
