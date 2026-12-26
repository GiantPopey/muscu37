import SwiftUI

/// L'écran d'une étape
struct EtapePlein: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    let a: Accueil
    let e: EtapeVue
    /// Écran affiché : ses dessins bougent, un seul à la fois
    let visible: Bool
    /// Mini-barre du coach en bas
    let mini: Bool
    let conseils: [Advice]
    let revoir: (Advice) -> Void
    /// Rond touché pendant l'étape (place dans le coach)
    let toucher: (Int) -> Void
    let action: (Int?) -> Void
    @State private var depart = Date()
    /// Deux répétitions par exercice, ou par côté
    private static let tour = Pose.cycle * 2

    /// Ce qui bouge, dans l'ordre de la séance : chaque exercice, puis chaque côté s'il se fait un côté à la fois
    private var scenes: [(ex: Int, cote: Cote?)] {
        e.block.ex.enumerated().flatMap { n, x -> [(ex: Int, cote: Cote?)] in
            P.unCote(store.actual(x, a.draft)) ? [(n, .gauche), (n, .droite)] : [(n, nil)]
        }
    }

    var body: some View {
        let s = scenes
        TimelineView(.periodic(from: depart, by: Self.tour)) { tl in
            let n = ExerciseAnimation.figee || !visible || s.isEmpty ? 0 : Int((tl.date.timeIntervalSince(depart) + 0.05) / Self.tour) % s.count
            page(s.isEmpty ? (ex: 0, cote: nil) : s[max(0, n)])
        }
        .onChange(of: visible) { _, v in if v { depart = Date() } }
    }

    private func page(_ scene: (ex: Int, cote: Cote?)) -> some View {
        VStack(spacing: 8) {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(info).font(.footnote.weight(.semibold)).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.6)
                BadgeSimple(e: e)
            }
            // À gauche du choix plein écran ou liste
            .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading).padding(.trailing, 36)
            .accessibilityIdentifier("plein-info-\(e.id)")
            ForEach(Array(e.block.ex.enumerated()), id: \.element) { n, x in
                exercice(x, n, bouge: scene.ex == n, cote: scene.cote)
            }
        }
        // La colonne de droite s'arrête au-dessus du bouton : lui est centré sur l'écran, comme la barre d'onglets
        .padding(.trailing, 62)
            if let ordre { Text(ordre).font(.footnote.weight(.semibold)).foregroundStyle(T.sub).lineLimit(2).frame(maxWidth: .infinity) }
            bas.guideCible(visible && a.saved == nil && !a.ouverte ? .demarrer : nil)
        }
        .padding(.horizontal, 22).padding(.top, 6)
        // Place de la mini-barre du coach
        .padding(.bottom, mini ? 86 : 12)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// « Étape 2 sur 6 · Superset 3/7 · 14 min », ou « Étape 2 sur 6 · 3 séries sur 20 » une fois commencée
    private var info: String {
        let debut = String(localized: "Étape \(e.id + 1) sur \(a.etapes.count)") + " · "
        if e.total > 0, e.etat == .enCours || e.reprenable { return debut + (e.faites == 1 ? String(localized: "1 série sur \(e.total)") : String(localized: "\(e.faites) séries sur \(e.total)")) }
        let b = e.block
        let genre = switch b.kind {
        case .k37: b.ex.count > 1 ? L("Superset 3/7") : "3/7"
        case .heavy: String(localized: "Force \(e.fmt)")
        case .classic: b.ex.count > 1 ? L("Superset") : L("Classique")
        case .cardio: L("Cardio")
        }
        return debut + genre + " · " + nf(P.minutes(b)) + L(" min")
    }

    private var ordre: String? {
        if e.etat == .enCours, e.total > 0 { return L("Touche un rond pour aller à une série") }
        // La durée est déjà en haut
        return e.block.kind != .classic ? nil : P.subtitle(e.block, fmt: e.fmt).components(separatedBy: " · ").dropLast().joined(separator: " · ")
    }

    private func exercice(_ x: String, _ n: Int, bouge: Bool, cote: Cote?) -> some View {
        let real = store.actual(x, a.draft), deux = e.block.ex.count > 1, unCote = P.unCote(real)
        let actif = visible && bouge
        return VStack(alignment: .leading, spacing: 6) {
            Group {
                if ExerciseAnimation.available(real) {
                    ExerciseAnimation(ex: real, paused: !actif, period: Pose.cycle, origin: actif ? depart : .distantFuture)
                        .scaleEffect(x: bouge && cote == .droite ? -1 : 1)
                        .opacity(!bouge && deux ? 0.3 : 1)
                } else {
                    Image(systemName: P.icon(real)).font(.system(size: 70)).foregroundStyle(T.accent).opacity(!bouge && deux ? 0.3 : 1)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 56, maxHeight: .infinity)
            .animation(.easeInOut(duration: 0.25), value: bouge)
            HStack(spacing: 6) {
                if deux { pastille(n == 0 ? L("1 · En premier") : String(localized: "\(n + 1) · Ensuite"), .white, n == 0 ? T.accent : T.ink) }
                if unCote {
                    cotePastille(L("Gauche"), T.accent, bouge && cote == .gauche)
                    cotePastille(L("Droite"), Color(hex: 0x2F6FDB), bouge && cote == .droite)
                }
            }
            NomExercice(ex: real, titre: P.name(real, fmt: e.fmt), police: .title3.weight(.heavy)).lineLimit(2).minimumScaleFactor(0.7)
            if e.block.kind != .cardio { series(x, real) }
            if let c = conseils.first(where: { $0.ex == x && $0.fmt == e.fmt }) {
                Button { revoir(c) } label: {
                    Label("Passer à \(nf(c.to)) kg ?", systemImage: c.to >= c.from ? "arrow.up" : "arrow.down").labelStyle(.titleAndIcon)
                        .font(.footnote.weight(.heavy)).foregroundStyle(T.accent).fixedSize()
                        .padding(.horizontal, 12).frame(height: 28).background(Capsule().fill(T.accentSoft))
                        .contentShape(Rectangle().inset(by: -8))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("revoir-\(x)")
            }
        }
    }

    private func series(_ x: String, _ real: String) -> some View {
        HStack(spacing: 8) {
            if !Store.bodyweight.contains(real) {
                let vide = ui.missingKg.contains(a.day.id + "|" + a.week + "|" + x + "|" + e.fmt)
                if a.saved != nil {
                    Text((a.draft.kg[x + "|" + e.fmt]).map { nf($0) + " kg" } ?? "–").font(.title3.weight(.bold).monospacedDigit()).frame(minHeight: 44)
                } else {
                    ChargeCapsule(x: x, fmt: e.fmt, day: a.day.id, week: a.week, serree: true)
                        .overlay(Capsule().strokeBorder(T.accent, lineWidth: vide ? 2.5 : 0))
                        .onChange(of: a.draft.kg[x + "|" + e.fmt]) { _, v in if v != nil { ui.missingKg.remove(a.day.id + "|" + a.week + "|" + x + "|" + e.fmt) } }
                }
            }
            let ronds = store.ronds(x, e, a.draft)
            HStack(spacing: 3) {
                ForEach(ronds) { r in
                    if e.etat == .enCours {
                        Button { toucher(r.id + CoachEngine.shared.chauffe) } label: { rond(r).contentShape(Rectangle().inset(by: -8)) }.buttonStyle(.plain)
                            .accessibilityIdentifier("rond-\(x)-\(r.texte)")
                    } else { rond(r) }
                }
            }
        }
    }

    private func rond(_ r: Rond) -> some View {
        Text(r.texte).font(.caption.weight(.bold)).foregroundStyle(r.faite ? .white : T.sub)
            .frame(width: 23, height: 23)
            .background(Circle().fill(r.faite ? T.ok : .clear))
            .overlay(Circle().strokeBorder(r.faite ? T.ok : Color(hex: 0xBDBDB8), lineWidth: 1.5))
            .accessibilityLabel(Text("Série de \(r.texte)")).accessibilityValue(r.faite ? L("Faite") : L("À faire"))
    }

    /// Le bouton du bas : pendant l'étape, la mini-barre du coach le remplace
    @ViewBuilder private var bas: some View {
        let id = "plein-\(e.id)"
        if a.saved != nil {
            bouton(L("Refaire"), "arrow.clockwise", id) { action(nil) }.buttonStyle(PrimaryButton(color: Color(hex: 0x6E6E6A)))
        } else if e.etat != .enCours || !mini {
            VStack(spacing: 8) {
                if !e.reprenable, e.finie || e.etat == .nonFaite {
                    Label(e.finie ? L("Étape faite") : L("Non fait"), systemImage: e.finie ? "checkmark.circle.fill" : "xmark.circle")
                        .font(.subheadline.weight(.heavy)).foregroundStyle(e.finie ? T.ok : T.sub).frame(maxWidth: .infinity)
                }
                BoutonEtape(e: e, a: a, id: id) { action(e.id) }
            }
        }
    }

    private func bouton(_ t: String, _ icone: String, _ id: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(t, systemImage: icone).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 8) }
            .accessibilityIdentifier(id)
    }

    private func pastille(_ t: String, _ c: Color, _ fond: Color) -> some View {
        Text(t).font(.caption.weight(.heavy)).foregroundStyle(c).lineLimit(1).fixedSize()
            .padding(.horizontal, 10).padding(.vertical, 5).background(Capsule().fill(fond))
    }
    private func cotePastille(_ t: String, _ c: Color, _ oui: Bool) -> some View {
        pastille(t, oui ? .white : T.sub, oui ? c : Color(hex: 0xDEDED9))
    }
}

/// « En cours » ou « En partie », à côté du titre de l'étape
struct BadgeSimple: View {
    let e: EtapeVue
    var body: some View {
        if e.etat == .enCours || e.etat == .enPartie {
            let vif = e.etat == .enCours
            Text(vif ? L("En cours") : L("En partie")).font(.caption.weight(.heavy)).foregroundStyle(vif ? T.accent : T.part).fixedSize()
                .padding(.horizontal, 9).padding(.vertical, 3).background(Capsule().fill(vif ? T.accentSoft : T.partSoft))
        }
    }
}
