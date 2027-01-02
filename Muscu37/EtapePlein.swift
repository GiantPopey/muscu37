import SwiftUI

/// L'écran d'une étape
struct EtapePlein: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    @Environment(\.accessibilityReduceMotion) private var reduit
    let a: Accueil
    let e: EtapeVue
    /// Écran affiché : ses dessins bougent, un seul à la fois
    let visible: Bool
    /// Mini-barre du coach en bas
    let mini: Bool
    /// iPhone SE : les dessins passent à droite des noms
    let petit: Bool
    let conseils: [Advice]
    let revoir: (Advice) -> Void
    /// Rond touché pendant l'étape (place dans le coach)
    let toucher: (Int) -> Void
    let action: (Int?) -> Void
    @State private var depart = Date()
    /// Deux répétitions par exercice, ou par côté
    private static let tour = Pose.cycle * 2
    /// Place des boutons Muscles et Modifier : à droite du dessin, du nom et des ronds du premier exercice
    private var colonne: CGFloat { petit ? 50 : 62 }
    /// Écran agrandi (320 pt) : les ronds passent sous la charge
    private var etroit: Bool { UIScreen.main.bounds.width < 350 }

    /// Haut de ces boutons dans une page de hauteur `h` : en face de « En premier », d'après la mise en page ci-dessous
    /// (ligne d'info, deux exercices égaux, bouton) ; un seul exercice : même place, à côté de son dessin
    static func hautColonne(_ h: CGFloat, mini: Bool, sansBouton: Bool) -> CGFloat {
        let info: CGFloat = 44, textes: CGFloat = 103, bas: CGFloat = mini ? (sansBouton ? 86 : 160) : 98
        return max(info, info + (h - info - bas) / 2 - textes)
    }
    private var deux: Bool { e.block.ex.count > 1 }

    /// Ce qui bouge, dans l'ordre de la séance : chaque exercice, puis chaque côté s'il se fait un côté à la fois
    private var scenes: [(ex: Int, cote: Cote?)] {
        e.block.ex.enumerated().flatMap { n, x -> [(ex: Int, cote: Cote?)] in
            P.unCote(store.actual(x, a.draft)) ? [(n, .gauche), (n, .droite)] : [(n, nil)]
        }
    }

    var body: some View {
        let s = scenes
        TimelineView(.periodic(from: depart, by: Self.tour)) { tl in
            let n = ExerciseAnimation.figee || reduit || !visible || s.isEmpty ? 0 : Int((tl.date.timeIntervalSince(depart) + 0.05) / Self.tour) % s.count
            page(s.isEmpty ? (ex: 0, cote: nil) : s[max(0, n)])
        }
        .onChange(of: visible) { _, v in if v { depart = Date() } }
    }

    private func page(_ scene: (ex: Int, cote: Cote?)) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            info.font(.subheadline).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.6)
                // À gauche du choix plein écran ou liste
                .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading).padding(.trailing, 94)
                .accessibilityIdentifier("plein-info-\(e.id)")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(e.block.ex.enumerated()), id: \.element) { n, x in
                    exercice(x, n, bouge: scene.ex == n, cote: scene.cote)
                }
            }
            .layoutPriority(1)
            // Un seul exercice, ou petit iPhone : le vide reste en bas
            if !deux || petit { Spacer(minLength: 0) }
            bas.padding(.top, 12).cibleEssai(visible && a.saved == nil && !a.ouverte)
        }
        .padding(.horizontal, 20)
        // Place de la mini-barre du coach
        .padding(.bottom, mini ? 86 : 24)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// « Étape 2 sur 6 · Superset 3/7 · 14 min », « · 3 séries sur 20 » une fois commencée, « · Fait » à la fin
    private var info: Text {
        let debut = Text(String(localized: "Étape \(e.id + 1) sur \(a.etapes.count)") + " · ")
        if e.total > 0, e.etat == .enCours || e.reprenable {
            return debut + Text(e.faites == 1 ? String(localized: "1 série sur \(e.total)") : String(localized: "\(e.faites) séries sur \(e.total)"))
        }
        func etat(_ t: String, _ c: Color) -> Text { debut + Text(t).bold().foregroundColor(c) }
        switch e.etat {
        case .faite: return etat(L("Fait"), T.ok)
        case .enPartie: return etat(L("En partie"), T.part)
        case .nonFaite: return etat(L("Non fait"), T.sub)
        case .enCours: return etat(L("En cours"), T.accent)
        case .aFaire: break
        }
        let b = e.block, duree = " · " + nf(P.minutes(b)) + L(" min")
        let genre: String = switch b.kind {
        case .k37: (deux ? L("Superset 3/7") : "3/7") + duree
        case .heavy: String(localized: "Force \(e.fmt)") + duree
        case .classic: (deux ? L("Superset") : L("Classique")) + duree
        // La durée est sous le nom
        case .cardio: L("Cardio")
        }
        return debut + Text(genre)
    }

    @ViewBuilder private func exercice(_ x: String, _ n: Int, bouge: Bool, cote: Cote?) -> some View {
        let real = store.actual(x, a.draft)
        VStack(alignment: .leading, spacing: 5) {
            if petit, deux {
                HStack(alignment: .bottom, spacing: 6) {
                    pastilles(real, n, bouge, cote)
                    Spacer(minLength: 0)
                    dessin(real, bouge, cote).frame(width: 90).frame(minHeight: 40, maxHeight: 96)
                }
                .padding(.trailing, n == 0 ? colonne : 0)
                nom(real).padding(.trailing, n == 0 ? colonne : 0)
            } else {
                dessin(real, bouge, cote).frame(maxWidth: .infinity, minHeight: 40, maxHeight: deux ? .infinity : 280).padding(.trailing, colonne)
                pastilles(real, n, bouge, cote)
                nom(real).padding(.trailing, deux && n == 0 ? colonne : 0)
            }
            if e.block.kind == .cardio { Text(P.subtitle(e.block, fmt: e.fmt)).font(.body.weight(.medium)).foregroundStyle(T.sub) } else { series(x, real).padding(.trailing, deux && n == 0 ? colonne : 0) }
            if let c = conseils.first(where: { $0.ex == x && $0.fmt == e.fmt }) {
                BoutonConseil(conseil: c, id: "revoir-\(x)") { revoir(c) }
            }
        }
    }

    private func dessin(_ real: String, _ bouge: Bool, _ cote: Cote?) -> some View {
        let actif = visible && bouge
        return Group {
            if ExerciseAnimation.available(real) {
                ExerciseAnimation(ex: real, paused: !actif, period: Pose.cycle, origin: actif ? depart : .distantFuture)
                    .scaleEffect(x: bouge && cote == .droite ? -1 : 1)
            } else {
                Image(systemName: P.icon(real)).font(.system(size: petit ? 40 : 70)).foregroundStyle(T.accent).frame(maxHeight: .infinity)
            }
        }
        .opacity(!bouge && deux && !reduit ? 0.3 : 1)
        .animation(.easeInOut(duration: 0.25), value: bouge)
    }

    private func pastilles(_ real: String, _ n: Int, _ bouge: Bool, _ cote: Cote?) -> some View {
        HStack(spacing: 6) {
            if deux { pastille(n == 0 ? L("En premier") : L("Ensuite"), .white, n == 0 ? T.accent : T.ink) }
            if P.unCote(real) {
                cotePastille(L("Gauche"), T.accent, bouge && cote == .gauche)
                cotePastille(L("Droite"), Color(hex: 0x2F6FDB), bouge && cote == .droite)
            }
        }
    }

    private func nom(_ real: String) -> some View {
        NomExercice(ex: real, titre: P.name(real, fmt: e.fmt), police: deux ? Font.title3.weight(.heavy) : T.display(38)).lineLimit(petit ? 1 : 2).minimumScaleFactor(0.7)
    }

    private func series(_ x: String, _ real: String) -> some View {
        let rangee = etroit ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))
        return rangee {
            if !Store.bodyweight.contains(real) {
                let cle = a.day.id + "|" + a.week + "|" + x + "|" + e.fmt
                if a.saved != nil {
                    Text((a.draft.kg[x + "|" + e.fmt]).map { nf($0) + " kg" } ?? "–").font(.title3.weight(.bold).monospacedDigit()).frame(minHeight: 44)
                } else {
                    ChargeCapsule(x: x, fmt: e.fmt, day: a.day.id, week: a.week, serree: true)
                        .overlay(Capsule().strokeBorder(T.accent, lineWidth: ui.missingKg.contains(cle) ? 2.5 : 0))
                        .onChange(of: a.draft.kg[x + "|" + e.fmt]) { _, v in if v != nil { ui.missingKg.remove(cle) } }
                }
            }
            // Petit écran ou charge longue : les ronds se serrent
            ViewThatFits(in: .horizontal) {
                // Cinq ronds (3/7) : plus petits et serrés, pour ne pas toucher « Modifier »
                if e.block.kind != .k37 { ronds(x, cote: 27, ecart: 7) }
                ronds(x, cote: 25, ecart: 4)
                ronds(x, cote: 21, ecart: 3)
            }
        }
    }

    private func ronds(_ x: String, cote: CGFloat, ecart: CGFloat) -> some View {
        HStack(spacing: ecart) {
            ForEach(store.ronds(x, e, a.draft)) { r in
                if e.etat == .enCours {
                    Button { toucher(r.id + CoachEngine.shared.chauffe) } label: { rond(r, cote).contentShape(Rectangle().inset(by: -ecart / 2)).padding(.vertical, 8).contentShape(Rectangle()).padding(.vertical, -8) }.buttonStyle(.plain)
                        .accessibilityIdentifier("rond-\(x)-\(r.texte)")
                } else { rond(r, cote) }
            }
        }
    }

    private func rond(_ r: Rond, _ cote: CGFloat) -> some View {
        Text(r.texte).font(.footnote.weight(.bold)).foregroundStyle(r.faite ? .white : T.sub)
            .frame(width: cote, height: cote)
            .background(Circle().fill(r.faite ? T.ok : .clear))
            .overlay(Circle().strokeBorder(r.faite ? T.ok : Color(hex: 0xCFCFCA), lineWidth: 2))
            .accessibilityLabel(Text("Série de \(r.texte)")).accessibilityValue(r.faite ? L("Faite") : L("À faire"))
    }

    /// Le bouton du bas : pendant l'étape, la mini-barre du coach le remplace
    @ViewBuilder private var bas: some View {
        let id = "plein-\(e.id)"
        if a.saved != nil {
            Button { action(nil) } label: { Label("Refaire", systemImage: "arrow.counterclockwise") }.buttonStyle(SecondaryButton()).accessibilityIdentifier(id)
        } else if e.etat != .enCours || !mini {
            BoutonEtape(e: e, a: a, id: id) { action(e.id) }
        }
    }

    private func pastille(_ t: String, _ c: Color, _ fond: Color) -> some View {
        Text(t).font(.footnote.weight(.bold)).foregroundStyle(c).lineLimit(1).fixedSize()
            .padding(.horizontal, 11).padding(.vertical, 4).background(Capsule().fill(fond))
    }
    private func cotePastille(_ t: String, _ c: Color, _ oui: Bool) -> some View {
        pastille(t, oui ? .white : T.ink, oui ? c : T.card)
    }
}

/// « Passer à 42,5 kg ? », en noir sous la charge
struct BoutonConseil: View {
    let conseil: Advice
    let id: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text("Passer à \(nf(conseil.to)) kg ?").font(.footnote.weight(.bold)).foregroundStyle(.white).lineLimit(1).fixedSize()
                .padding(.horizontal, 14).frame(height: 32).background(Capsule().fill(T.ink))
                .contentShape(Rectangle().inset(by: -6))
        }
        .buttonStyle(Nu())
        .accessibilityIdentifier(id)
    }
}
