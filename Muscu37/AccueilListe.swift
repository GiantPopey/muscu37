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
        case .enPartie: return e.reprenable ? n ?? L("En partie") : L("En partie")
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
        .buttonStyle(Nu())
        .accessibilityHint(Text("Affiche ses muscles"))
        .accessibilityIdentifier("nom-\(ex)")
        .sheet(isPresented: $muscles) { MuscleSheet(ex: ex).presentationDetents([.large]) }
    }
}

extension TodayView {
    /// « Les 6 étapes · Modifier », et le choix entre liste et plein écran
    func enTeteEtapes(_ a: Accueil) -> some View {
        HStack(spacing: 12) {
            Text(a.saved != nil ? L("Ce que tu as fait") : a.etapes.count == 1 ? L("1 étape") : String(localized: "Les \(a.etapes.count) étapes")).font(.headline.weight(.heavy)).foregroundStyle(T.ink)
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
            ForEach(a.etapes, id: \.cle) { e in
                VStack(spacing: 0) {
                    rangee(e, a, conseils)
                    if e.id != a.etapes.last?.id {
                        Divider().padding(.leading, 52).opacity(rangeeGlissee == e.id || rangeeGlissee == e.id + 1 ? 0 : 1)
                    }
                }
                .zIndex(rangeeGlissee == e.id ? 1 : 0)
                // Retirée en glissant : elle finit son chemin vers la gauche
                .transition(rangeeGlissee == e.id ? .move(edge: .leading).combined(with: .opacity) : .opacity)
            }
        }
        .card()
        // Faite avec le coach : ses séries sont vraies, on demande avant de les effacer
        .alert(aDecocher.map { String(localized: "Décocher l'étape \($0.id + 1) ?") } ?? "", isPresented: Binding(get: { aDecocher != nil }, set: { if !$0 { aDecocher = nil } })) {
            Button("Décocher", role: .destructive) { if let e = aDecocher { aDecocher = nil; decocher(e, a) } }
            Button("Annuler", role: .cancel) { aDecocher = nil }
        } message: { Text("Ses séries faites avec le coach seront effacées.") }
        .confirmationDialog(etapeRetiree.map { L("Retirer l'étape") + " \($0.id + 1)" } ?? "", isPresented: Binding(get: { etapeRetiree != nil }, set: { if !$0 { etapeRetiree = nil; rangeeGlissee = nil } }),
                            titleVisibility: .visible) {
            Button("Pour la séance d'aujourd'hui seulement") { retirerEtape(a, aujourdhui: true) }
            if !(etapeRetiree.map { e in e.block.ex.allSatisfy { Edition.duJourSeulement($0, e.block, a.day.plan) } } ?? false) {
                Button("Retirer du programme", role: .destructive) { retirerEtape(a, aujourdhui: false) }
            }
            Button("Annuler", role: .cancel) { etapeRetiree = nil; rangeeGlissee = nil }
        } message: {
            Text(etapeRetiree?.block.ex.map { P.name(store.actual($0, a.draft)) }.joined(separator: " + ") ?? "")
        }
    }

    private func retirerEtape(_ a: Accueil, aujourdhui: Bool) {
        guard let e = etapeRetiree else { return }
        etapeRetiree = nil
        ui.annulable(L("Étape retirée"), store) {
            withAnimation(.snappy) {
                depliee = nil
                rangeeGlissee = nil
                store.editer(a.day.id, week: a.week) { p, date in
                    for x in e.block.ex { Edition.retirer(x, de: e.block.id, &p, jour: aujourdhui ? date : nil) }
                }
            }
        }
    }

    /// Une étape : toucher un nom montre ses muscles, le reste de la ligne déplie l'étape (une seule à la fois)
    private func rangee(_ e: EtapeVue, _ a: Accueil, _ conseils: [Advice]) -> some View {
        let calme = e.finie || e.etat == .nonFaite, ouverte = depliee == e.id && a.saved == nil
        return VStack(spacing: 0) {
            // Pas pendant qu'une étape tourne dans le coach
            if a.saved == nil, a.coach == nil {
                Glissable(ouvert: Binding(get: { rangeeGlissee == e.id }, set: { rangeeGlissee = $0 ? e.id : nil }), tempo: nil, marge: 0,
                          retirer: { etapeRetiree = e }) { ligneEtape(e, a, conseils, calme, ouverte) }
            } else { ligneEtape(e, a, conseils, calme, ouverte) }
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

    private func ligneEtape(_ e: EtapeVue, _ a: Accueil, _ conseils: [Advice], _ calme: Bool, _ ouverte: Bool) -> some View {
            ZStack {
                Button { ouvrir(e.id, a) } label: { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(Nu())
                    .accessibilityLabel(Text("Étape \(e.id + 1)")).accessibilityValue(valeur(e, a))
                    .accessibilityHint(a.saved != nil ? Text("Modifie la séance") : ouverte ? Text("Replie l'étape") : Text("Déplie l'étape"))
                    .accessibilityIdentifier("etape-\(e.id)")
                HStack(spacing: 10) {
                    numero(e, a)
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(Array(e.block.ex.enumerated()), id: \.element) { n, x in
                            let real = store.actual(x, a.draft)
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                // Une seule taille pour tous les noms : un nom très long passe sur 2 lignes
                                NomExercice(ex: real, titre: P.name(real, fmt: e.fmt), police: .system(size: 13.5, weight: .semibold), couleur: calme ? T.sub : T.ink)
                                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                                if n == 0, e.etat == .enCours || e.etat == .enPartie { BadgeEtape(e: e).allowsHitTesting(false) }
                                // Dépliée : la charge se règle dessous
                                else if !ouverte { charge(x, real, e, a, conseils).allowsHitTesting(false) }
                            }
                        }
                        if e.block.kind == .cardio {
                            Text(P.subtitle(e.block, fmt: e.fmt)).font(.subheadline).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.8).allowsHitTesting(false)
                        }
                    }
                    Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(ouverte ? T.accent : Color(hex: 0xA9A9AE))
                        .rotationEffect(.degrees(ouverte ? 90 : 0)).allowsHitTesting(false).accessibilityHidden(true)
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
                // Toute la ligne se touche ; les noms et le numéro gardent leur bouton
                .contentShape(Rectangle())
                .onTapGesture { ouvrir(e.id, a) }
            }
    }

    /// Décocher : les séries et le ressenti de l'étape partent, ses charges restent ; annulable 10 secondes
    private func decocher(_ e: EtapeVue, _ a: Accueil) {
        ui.annulable(L("Étape décochée"), store) {
            withAnimation(.snappy) {
                store.effacerEtape(day: a.day.id, week: a.week, block: e.id, charges: false)
                // Plus rien de fait : la séance n'a pas commencé
                var d = store.draft(a.day.id, a.week)
                if d.res.isEmpty, d.times.isEmpty {
                    d.started = nil; d.declaredAt = nil; d.touche = nil
                    store.data.drafts[store.draftKey(a.day.id, a.week)] = d
                    store.save()
                }
            }
        }
        Haptics.tap()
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
