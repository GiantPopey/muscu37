import SwiftUI

/// Une étape par écran : on glisse vers le haut ou le bas pour voir les autres. Rien ne démarre ni ne s'arrête en glissant.
struct PleinEcran: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    let a: Accueil
    @Binding var dayId: String
    @Binding var etape: Int?
    let versListe: () -> Void
    let muscles: () -> Void
    let modifier: () -> Void
    /// Charges à revoir : pastille à côté de l'exercice, qui ouvre les conseils
    let conseils: [Advice]
    let revoir: () -> Void
    let terminer: () -> Void
    let abandonner: () -> Void
    /// « Enregistrer » ou « Refaire » ; nil : lancer l'étape montrée
    let action: (Int?) -> Void
    @State private var engine = CoachEngine.shared
    @State private var serie: SerieTouchee?
    @State private var versCoach = false

    var body: some View {
        VStack(spacing: 0) {
            onglets
            GeometryReader { g in
            // La page va jusqu'en bas de l'écran, sous la barre d'onglets : sinon chaque étape se décale un peu plus que la précédente
            let bas = g.safeAreaInsets.bottom
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(a.etapes) { e in
                        EtapePlein(a: a, e: e, visible: visible == e.id && !(engine.active && !engine.minimized), mini: engine.active && engine.minimized,
                                   conseils: conseils, revoir: revoir, toucher: { serie = SerieTouchee(id: $0) }, action: action)
                            .padding(.bottom, bas)
                            .frame(width: g.size.width, height: g.size.height + bas)
                            .id(e.id)
                    }
                    // Après la dernière étape : ce qui reste, terminer ou abandonner
                    if a.commencee {
                        FinPlein(a: a, mini: engine.active && engine.minimized, aller: { i in withAnimation(.snappy) { etape = i } },
                                 terminer: { if a.aEnregistrer { action(nil) } else { terminer() } }, abandonner: abandonner)
                            .padding(.bottom, bas)
                            .frame(width: g.size.width, height: g.size.height + bas)
                            .id(a.etapes.count)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $etape)
            .scrollIndicators(.hidden)
            .ignoresSafeArea(edges: .bottom)
            }
            .overlay(alignment: .trailing) { colonne }
        }
        // Au milieu de l'écran entier
        .overlay(alignment: .leading) { reperes.frame(maxHeight: .infinity).ignoresSafeArea() }
        .background(LinearGradient(colors: [T.bg, Color(hex: 0xE6E6E0)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .onAppear { if etape == nil { etape = a.prochaine ?? 0 } }
        .onChange(of: a.day.id) { etape = a.prochaine ?? 0 }
        .sheet(item: $serie, onDismiss: {
            guard versCoach else { return }
            versCoach = false
            engine.minimized = false
        }) { s in
            SeriesSheet(index: s.id, apres: { versCoach = true }).presentationDetents([.height(250)])
        }
    }

    private var visible: Int { min(etape ?? a.prochaine ?? 0, max(0, a.etapes.count - (a.commencee ? 0 : 1))) }

    /// Retour à la liste, puis les séances
    private var onglets: some View {
        HStack(spacing: 0) {
            Button(action: versListe) {
                Image(systemName: "line.3.horizontal").font(.title3.weight(.bold)).foregroundStyle(T.ink)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel(Text("Liste")).accessibilityIdentifier("vue-liste")
            ForEach(P.days) { d in
                let ici = d.id == a.day.id
                Button { withAnimation(.snappy) { dayId = d.id } } label: {
                    Text(d.titleL).font(.subheadline.weight(ici ? .heavy : .semibold)).foregroundStyle(ici ? T.ink : T.sub)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .overlay(alignment: .bottom) { if ici { Capsule().fill(T.accent).frame(width: 30, height: 3).offset(y: -4) } }
                        .contentShape(Rectangle())
                }
                .accessibilityAddTraits(ici ? .isSelected : [])
            }
        }
        .buttonStyle(.plain)
        .padding(.leading, 12).padding(.trailing, 8).padding(.top, 4)
    }

    /// Où l'on est dans la séance
    private var reperes: some View {
        VStack(spacing: 5) {
            ForEach(a.etapes) { e in
                Capsule().fill(e.id == visible ? T.accent : e.finie ? T.ok : Color(hex: 0xCDCDC7)).frame(width: 4, height: e.id == visible ? 26 : 12)
            }
            if a.commencee {
                let ici = visible == a.etapes.count
                Capsule().fill(ici ? T.accent : Color(hex: 0xCDCDC7)).frame(width: 4, height: ici ? 26 : 12)
            }
        }
        .padding(.leading, 6)
        .animation(.snappy, value: visible)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Profil, muscles de la séance, modifier : les mêmes pages que depuis la liste
    private var colonne: some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                ProfileHeaderButton(size: 50)
                Text("Profil").font(.caption2.weight(.bold)).foregroundStyle(T.ink).accessibilityHidden(true)
            }
            rond(L("Muscles"), id: "muscles-du-jour", muscles) { Image("bras").resizable().scaledToFit().frame(width: 25, height: 25) }
            rond(L("Modifier"), id: a.saved != nil ? "seance-du-jour" : "Modifier", modifier) { Image(systemName: "square.and.pencil").font(.system(size: 18, weight: .semibold)) }
        }
        .padding(.trailing, 14)
    }

    private func rond(_ nom: String, id: String, _ action: @escaping () -> Void, @ViewBuilder icone: () -> some View) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                icone().foregroundStyle(T.accent).frame(width: 46, height: 46).background(Circle().fill(T.accentSoft))
                Text(nom).font(.caption2.weight(.bold)).foregroundStyle(T.ink)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nom)
        .accessibilityIdentifier(id)
    }
}

struct SerieTouchee: Identifiable { let id: Int }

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
    let revoir: () -> Void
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
                Text(info).font(.footnote.weight(.semibold)).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.75)
                BadgeSimple(e: e)
            }
            .frame(maxWidth: .infinity)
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
                if let c = conseils.first(where: { $0.ex == x && $0.fmt == e.fmt }) {
                    Button(action: revoir) {
                        Label(nf(c.to) + " kg", systemImage: c.to >= c.from ? "arrow.up" : "arrow.down").labelStyle(.titleAndIcon)
                            .font(.caption.weight(.heavy)).foregroundStyle(T.accent).fixedSize()
                            .padding(.horizontal, 10).padding(.vertical, 5).background(Capsule().fill(T.accentSoft))
                            .contentShape(Rectangle().inset(by: -8))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("Ouvre les charges à revoir"))
                    .accessibilityIdentifier("revoir-\(x)")
                }
                if unCote {
                    cotePastille(L("Gauche"), T.accent, bouge && cote == .gauche)
                    cotePastille(L("Droite"), Color(hex: 0x2F6FDB), bouge && cote == .droite)
                }
            }
            NomExercice(ex: real, titre: P.name(real, fmt: e.fmt), police: .title3.weight(.heavy), souligne: true).lineLimit(2).minimumScaleFactor(0.7)
            if e.block.kind != .cardio { series(x, real) }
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
        let ailleurs = a.coach != nil && a.coach != e.id
        if a.saved != nil {
            bouton(L("Refaire"), "arrow.clockwise") { action(nil) }.buttonStyle(PrimaryButton(color: Color(hex: 0x6E6E6A)))
        } else if a.aEnregistrer {
            bouton(L("Enregistrer"), "checkmark") { action(nil) }.buttonStyle(PrimaryButton())
        } else if e.etat == .enCours {
            if !mini { bouton(L("Reprendre"), "play.fill") { action(e.id) }.buttonStyle(PrimaryButton()) }
        } else if e.reprenable {
            let b = bouton(e.total > 0 ? String(localized: "Reprendre à la série \(e.faites + 1)") : L("Reprendre"), "play.fill") { action(e.id) }
            if ailleurs { b.buttonStyle(OutlineButton()) } else { b.buttonStyle(PrimaryButton()) }
        } else if e.finie || e.etat == .nonFaite {
            Label(e.finie ? L("Étape faite") : L("Non fait"), systemImage: e.finie ? "checkmark.circle.fill" : "xmark.circle")
                .font(.headline.weight(.heavy)).foregroundStyle(e.finie ? T.ok : T.sub).frame(maxWidth: .infinity, minHeight: 54)
        } else if ailleurs {
            bouton(String(localized: "Démarrer l'étape \(e.id + 1)"), "play.fill") { action(e.id) }.buttonStyle(OutlineButton())
        } else {
            bouton(a.ouverte ? String(localized: "Démarrer l'étape \(e.id + 1)") : L("Démarrer"), "play.fill") { action(e.id) }.buttonStyle(PrimaryButton())
        }
    }

    private func bouton(_ t: String, _ icone: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(t, systemImage: icone).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 8) }
            .accessibilityIdentifier("plein-\(e.id)")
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
