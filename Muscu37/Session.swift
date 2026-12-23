import SwiftUI

/// Bouton « Fin » du coach et « Arrêter » de la mini-barre : l'étape seulement, ou toute la séance. Toucher à côté : l'étape continue
struct FinDuCoach: ViewModifier {
    @Binding var ouvert: Bool
    @State private var garder = false
    @State private var engine = CoachEngine.shared

    func body(content: Content) -> some View {
        let velo = engine.minutesVelo
        content
            .confirmationDialog("Que veux-tu terminer ?", isPresented: $ouvert, titleVisibility: .visible) {
                Button("Abandonner l'étape") {
                    if engine.seriesFinies > 0 || engine.minutesVelo > 0 { garder = true } else { engine.abandonnerEtape(garder: false) }
                }
                Button("Terminer et enregistrer la séance") { engine.finishSession() }
            }
            .alert(String(localized: "Enregistrer l'étape \(engine.blockIndex + 1) ?"), isPresented: $garder) {
                Button(velo > 0 ? String(localized: "Oui, garder mes \(velo) min") : L("Oui, garder les séries faites")) { engine.abandonnerEtape(garder: true) }
                Button("Non, effacer l'étape", role: .destructive) { engine.abandonnerEtape(garder: false) }
                Button("Annuler", role: .cancel) {}
            } message: {
                Text(velo > 0 ? String(localized: "\(velo) min de vélo sur \(engine.minutesPrevues). La séance continue dans les deux cas.")
                     : engine.seriesFinies == 1 ? L("1 série faite. La séance continue dans les deux cas.")
                     : String(localized: "\(engine.seriesFinies) séries faites. La séance continue dans les deux cas."))
            }
    }
}

// MARK: Mini-barre du coach réduit (façon lecteur Apple Music)

struct MiniCoachBar: View {
    @State private var engine = CoachEngine.shared
    /// Glisser vers la gauche, comme dans Messages : le bouton « Arrêter » apparaît derrière la barre
    @State private var offset: CGFloat = 0
    @State private var startOffset: CGFloat?
    @State private var fin = false
    private let reveal: CGFloat = 96

    var body: some View {
        ZStack(alignment: .trailing) {
            // Arrêter pose la même question que « Fin » dans le coach
            Button { stop() } label: {
                VStack(spacing: 2) {
                    Image(systemName: "stop.fill").font(.headline)
                    Text("Arrêter").font(.caption.weight(.heavy))
                }
                .foregroundStyle(.white)
                .frame(width: reveal - 8)
                .frame(maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(T.accent))
            }
            .opacity(offset < -8 ? 1 : 0)
            .accessibilityIdentifier("arreter-seance")
            Button {
                // Barre décalée : un toucher la remet en place au lieu de rouvrir le coach
                if offset != 0 { withAnimation(.snappy) { offset = 0 }; return }
                engine.minimized = false
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(T.accentSoft)
                        Image(systemName: engine.isRest ? "timer" : "figure.strengthtraining.traditional")
                            .font(.headline).foregroundStyle(T.accent)
                    }
                    .frame(width: 40, height: 40)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(engine.isRest ? (engine.step?.label ?? "") : P.name(engine.step?.ex ?? ""))
                            .font(.subheadline.weight(.heavy)).foregroundStyle(T.ink).lineLimit(1)
                        Text(engine.free ? String(localized: "Minuteur") : (engine.step?.work == true ? (engine.step?.label ?? "")
                             : engine.nextWork.map { String(localized: "Ensuite : ") + ($0.isSegment ? $0.label : P.name($0.ex)) } ?? String(localized: "Fin de l'étape")))
                            .font(.caption).foregroundStyle(T.sub).lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    if engine.isRest {
                        TimelineView(.periodic(from: .now, by: 0.5)) { tl in
                            Text(mmss(engine.chrono(tl.date))).font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(T.ink)
                        }
                        Button { engine.togglePause() } label: {
                            Image(systemName: engine.isPaused ? "play.fill" : "pause.fill").font(.headline)
                                .frame(width: 40, height: 40).background(Circle().fill(T.line))
                        }
                        .foregroundStyle(T.ink)
                        .accessibilityLabel(engine.isPaused ? Text("Reprendre") : Text("Pause"))
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                // Toute la barre réagit au toucher, pas seulement l'icône (les espaces vides comptent aussi)
                .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(alignment: .bottom) {
                    // Fine ligne rouge : où j'en suis dans l'étape
                    if !engine.free { StepProgressBar(compact: true).allowsHitTesting(false).padding(.horizontal, 16).padding(.bottom, 3) }
                }
                .liquidGlass(22)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Rouvrir le coach")
            .accessibilityIdentifier("mini-coach")
            .offset(x: offset)
            // Prioritaire sur le bouton : dès 14 pt, c'est un glissement ; en dessous, le toucher rouvre le coach
            .highPriorityGesture(
                DragGesture(minimumDistance: 14, coordinateSpace: .global)   // la barre suit le doigt : mesurer dans son repère la faisait revenir
                    .onChanged { v in
                        guard abs(v.translation.width) > abs(v.translation.height) else { return }
                        if startOffset == nil { startOffset = offset }
                        offset = min(0, max(v.translation.width + (startOffset ?? 0), -reveal * 2.2))
                    }
                    .onEnded { _ in
                        startOffset = nil
                        if offset < -reveal * 1.8 { stop(); return }
                        withAnimation(.snappy) { offset = offset < -reveal / 2 ? -reveal : 0 }
                    }
            )
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityAction(named: Text("Arrêter la séance")) { stop() }
        .modifier(FinDuCoach(ouvert: $fin))
    }

    private func stop() {
        Haptics.tap()
        withAnimation(.snappy) { offset = 0 }
        if engine.free { engine.quit() } else { fin = true }
    }
}

// MARK: Bulle du mémo

/// Bulle du mémo : déplaçable au doigt, se colle au bord le plus proche (tout le pourtour de l'écran).
/// Bouton enfoncé, une croix apparaît dessous : la lâcher dessus masque la bulle (Profil › Bouton d'aide pour la remettre).
struct MemoBubble: View {
    @Environment(UIState.self) private var ui
    @AppStorage("memoHintSeen") private var hintSeen = false
    /// Bulle affichée ; masquée en la glissant sur la croix, réactivable dans Profil › Bouton d'aide
    @AppStorage("memoVisible") private var visible = true
    /// Bord (0 gauche, 1 droite, 2 haut, 3 bas) et position le long de ce bord (0…1)
    @AppStorage("memoEdge") private var edge = 1
    @AppStorage("memoAlong") private var along = 0.78
    @State private var drag: CGSize = .zero
    @State private var dragging = false
    @State private var overX = false
    @State private var pressed = false
    @State private var moved = false
    private let d: CGFloat = 56

    var body: some View {
        GeometryReader { geo in
            let area = CGRect(x: 12 + d / 2, y: 12 + d / 2, width: geo.size.width - 24 - d, height: geo.size.height - 24 - d)
            let base = point(in: area)
            // Croix de suppression juste sous la bulle (au-dessus si la bulle est en bas de l'écran)
            let cross = CGPoint(x: min(max(base.x, area.minX + 30), area.maxX - 30),
                                y: base.y + 110 <= area.maxY ? base.y + 110 : base.y - 110)
            ZStack {
                if dragging {
                    Image(systemName: "xmark")
                        .font(.system(size: 18, weight: .heavy)).foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(overX ? T.accent : T.ink.opacity(0.75)))
                        .scaleEffect(overX ? 1.25 : 1)
                        .position(cross)
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityHidden(true)
                }
                bubble
                    .position(x: base.x + drag.width, y: base.y + drag.height)
                    // Un seul geste : toucher ouvre le mémo ; bouton enfoncé, la croix apparaît ; glisser déplace, lâcher sur la croix masque
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { v in
                                if !pressed {
                                    pressed = true
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                        if pressed { withAnimation(.snappy) { dragging = true } }
                                    }
                                }
                                if !moved && hypot(v.translation.width, v.translation.height) > 8 {
                                    moved = true
                                    withAnimation(.snappy) { dragging = true }
                                }
                                guard moved else { return }
                                drag = v.translation
                                let p = CGPoint(x: base.x + v.translation.width, y: base.y + v.translation.height)
                                let near = hypot(p.x - cross.x, p.y - cross.y) < 48
                                if near != overX { overX = near; if near { Haptics.tap() } }
                            }
                            .onEnded { v in
                                if !moved {
                                    openMemo()
                                } else if overX {
                                    Haptics.success()
                                    withAnimation(.spring(response: 0.3)) { visible = false }
                                } else {
                                    snap(CGPoint(x: base.x + v.translation.width, y: base.y + v.translation.height), in: area)
                                }
                                pressed = false; moved = false
                                drag = .zero; overX = false
                                withAnimation(.snappy) { dragging = false }
                            }
                    )
            }
            .overlay(alignment: .topLeading) {
                if !hintSeen {
                    Text("Mémo de la méthode · glisse sur la croix pour masquer")
                        .font(.caption.weight(.heavy)).foregroundStyle(.white)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Capsule().fill(T.ink))
                        .fixedSize()
                        .position(x: min(max(base.x, 150), geo.size.width - 150), y: base.y - d * 0.9)
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
            }
        }
        .task {
            guard !hintSeen else { return }
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            withAnimation { hintSeen = true }
        }
    }

    private var bubble: some View {
        Image(systemName: "questionmark.bubble.fill")
            .font(.system(size: 24, weight: .bold)).foregroundStyle(.white)
            .frame(width: d, height: d)
            .background(Circle().fill(T.accent))
            .shadow(color: T.accent.opacity(0.35), radius: 10, y: 4)
            .scaleEffect(dragging ? (overX ? 0.8 : 1.1) : 1)
            .contentShape(Circle())
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { openMemo() }
            .accessibilityAction(named: Text("Masquer la bulle")) { visible = false }
            .accessibilityLabel("Mémo de la méthode")
            .accessibilityHint("Glisse-la sur la croix pour la masquer ; elle revient avec Profil, Bouton d'aide")
            .accessibilityIdentifier("memo")
    }

    private func openMemo() {
        hintSeen = true
        ui.showMemo = true
    }

    private func point(in r: CGRect) -> CGPoint {
        let t = min(max(along, 0), 1)
        switch edge {
        case 0: return CGPoint(x: r.minX, y: r.minY + r.height * t)
        case 2: return CGPoint(x: r.minX + r.width * t, y: r.minY)
        case 3: return CGPoint(x: r.minX + r.width * t, y: r.maxY)
        default: return CGPoint(x: r.maxX, y: r.minY + r.height * t)
        }
    }

    /// Colle la bulle au bord le plus proche du point lâché
    private func snap(_ p: CGPoint, in r: CGRect) {
        let x = min(max(p.x, r.minX), r.maxX), y = min(max(p.y, r.minY), r.maxY)
        let dists = [x - r.minX, r.maxX - x, y - r.minY, r.maxY - y]
        let e = dists.firstIndex(of: dists.min() ?? 0) ?? 1
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
            edge = e
            along = e < 2 ? Double((y - r.minY) / max(r.height, 1)) : Double((x - r.minX) / max(r.width, 1))
        }
    }
}

// MARK: Résumé d'une séance

struct SessionSummarySheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let log: LogItem

    var body: some View {
        let day = P.day(log.day)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(log.auto == true ? String(localized: "Séance clôturée automatiquement") : String(localized: "Séance enregistrée")).sectionLabel()
                        .accessibilityIdentifier("seance-enregistree")
                    Text("\(day.titleL) · \(D.label(log.date))").font(.title.weight(.heavy))
                    HStack(spacing: 10) {
                        stat(log.duree.map { hms($0) } ?? "—", String(localized: "durée totale"))
                        stat(log.active.map { hms($0) } ?? "—", String(localized: "sans les pauses"))
                        let n = log.entries.filter { $0.result != "skip" }.count
                        stat("\(n)", n == 1 ? L("exercice") : String(localized: "exercices"))
                    }
                    FlammeNote(log: log)
                    // Muscles réellement travaillés, et ceux prévus mais pas faits
                    let doneEx = log.entries.filter { $0.result != "skip" }.map(\.ex)
                    let done = Anatomy.muscles(doneEx)
                    let planned = Anatomy.muscles(day.blocks(log.week, on: log.date).flatMap(\.ex)).primary
                    let missed = planned.filter { !done.primary.contains($0) && !done.support.contains($0) }
                    if !done.primary.isEmpty || Anatomy.cardio(doneEx) {
                        MusclesRow(title: L("Muscles travaillés"), primary: done.primary, support: done.support, missed: missed, cardio: Anatomy.cardio(doneEx))
                    }
                    if log.auto == true {
                        Text("Tu n'avais pas terminé cette séance : ce qui était fait a été enregistré en partie. Tu peux corriger dans l'historique.")
                            .font(.subheadline).foregroundStyle(T.sub)
                    }
                    if let w = log.warm {
                        Label("Échauffement · \(w / 60) min", systemImage: "figure.walk").font(.subheadline.bold())
                            .frame(maxWidth: .infinity, alignment: .leading).padding(12).card()
                    }
                    ForEach(log.timing ?? [], id: \.step) { t in timingRow(t, day: day) }
                    ForEach(Array(log.entries.enumerated()), id: \.offset) { _, e in
                        HStack {
                            ResultDot(state: e.result).frame(width: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(P.name(e.ex)).font(.subheadline.bold())
                                Text(line(e, day: day)).font(.caption).foregroundStyle(T.sub)
                            }
                            Spacer()
                            if e.fast == true {
                                Text("Trop rapide").font(.caption2.weight(.bold)).foregroundStyle(Color(hex: 0x8A5A00))
                                    .padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().fill(Color(hex: 0xFCEFD6)))
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(T.bg)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Terminé") { dismiss() } } }
        }
    }

    /// Format et charge ; « En partie » dit où on s'est arrêté (comme la fiche Résultat) ; le vélo montre ses chiffres
    private func line(_ e: Entry, day: Day) -> String {
        if P.cardioEx.contains(e.ex) { return ExerciseLine.cardioNote(e) }
        var s = "\(P.fmtLabel(e.fmt)) · \(nf(e.kg)) kg"
        guard e.result == "part", let l = e.last else { return s }
        let blocks = day.blocks(log.week, on: log.date)
        if e.fmt == "37" { s += " · " + String(localized: "arrêté à \(l.map(String.init).joined(separator: " / "))") }
        else if let i = e.step, i < blocks.count {
            s += " · " + String(localized: "Séries réussies : \(l.first ?? 0) sur \(blocks[i].kind == .heavy ? 4 : blocks[i].sets)")
        }
        return s
    }

    private func stat(_ v: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(v).font(T.display(26)).foregroundStyle(T.ink).monospacedDigit()
            Text(l).font(.system(size: 10, weight: .bold)).textCase(.uppercase).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12).padding(.horizontal, 10).card()
    }

    private func timingRow(_ t: BlockTiming, day: Day) -> some View {
        let blocks = day.blocks(log.week, on: log.date)
        let title = t.step < blocks.count ? P.stepTitle(blocks[t.step], index: t.step) : String(localized: "Étape \(t.step + 1)")
        let avg: ([Int]) -> String = { a in a.isEmpty ? "—" : hms(Double(a.reduce(0, +)) / Double(a.count)) }
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.subheadline.bold())
                Spacer()
                Text(hms(Double(t.total))).font(.subheadline.monospacedDigit().bold())
            }
            Text("Série moyenne \(avg(t.work)) · repos moyen \(avg(t.rest))").font(.caption).foregroundStyle(T.sub)
        }
        .padding(12).card()
    }
}

/// Fin de séance : pourquoi la séance ne compte pas pour la flamme (ou quelles étapes ont été cochées trop vite),
/// ou la flamme sauvée par cette séance
struct FlammeNote: View {
    @Environment(Store.self) private var store
    let log: LogItem

    var body: some View {
        if let r = refus() {
            note(r.0, r.1, couleurs: (0xFFF4E5, 0xF2C27B, 0x8A5A00, 0x6B4A10)).accessibilityIdentifier("flamme-ne-compte-pas")
        } else if let r = sauvee() {
            note(r.0, r.1, couleurs: (0xFBE3E8, 0xF2A7B6, 0xA3112F, 0x7A1A30)).accessibilityIdentifier("flamme-sauvee")
        }
    }

    /// Séance qui ne compte pas, ou étapes validées trop vite
    private func refus() -> (String, String)? {
        let valide = Series.valide(log, cardioCompte: Series.apresRegulier(store.data.logs).contains(log.id))
        let vites = log.entries.filter { $0.fast == true && $0.extra != true }
        guard !valide || !vites.isEmpty else { return nil }
        var texte: [String] = []
        if !valide {
            let prevues = Series.prevues(log)
            let faites = Set(log.entries.filter { $0.extra != true && $0.fast != true && $0.result != "skip" }.compactMap(\.step)).count
            texte.append(String(localized: "Étapes faites : \(faites) sur \(prevues), il en faut au moins \((prevues + 1) / 2)."))
        }
        if vites.count == 1, let e = vites.first {
            texte.append(String(localized: "« \(P.name(e.ex)) » a été validée trop vite : ni XP ni record."))
        } else if vites.count > 1 {
            texte.append(String(localized: "\(vites.count) étapes ont été validées trop vite : ni XP ni record."))
        }
        return (valide ? L("Étape trop rapide") : L("Cette séance ne compte pas pour ta flamme"), texte.joined(separator: " "))
    }

    /// Flamme en danger ou glacée avant cette séance, allumée après
    private func sauvee() -> (String, String)? {
        let d = store.data, apres = store.serie
        let avant = Series.compute(d.logs.filter { $0.id != log.id }, absences: d.absences, achats: d.achatsGlacons, decharges: d.decharges)
        guard avant.etat == .faible || avant.etat == .glace, apres.etat == .normale || apres.etat == .halo, let e = apres.echeance else { return nil }
        return (avant.etat == .faible ? L("Flamme sauvée") : L("Flamme rallumée"),
                String(localized: "Cette séance compte pour la période ratée. Prochaine échéance : 2 séances d'ici \(e.formatted(.dateTime.weekday(.wide).day()))."))
    }

    private func note(_ titre: String, _ texte: String, couleurs c: (UInt32, UInt32, UInt32, UInt32)) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titre).font(.subheadline.weight(.bold)).foregroundStyle(Color(hex: c.2))
            Text(texte).font(.footnote).foregroundStyle(Color(hex: c.3)).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color(hex: c.0)))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color(hex: c.1), lineWidth: 1))
    }
}

// MARK: Retour après une pause

struct ReturnSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let days: Int
    let onPick: (String) -> Void
    @State private var pct: Int
    @State private var applied = false

    init(days: Int, onPick: @escaping (String) -> Void) {
        self.days = days
        self.onPick = onPick
        _pct = State(initialValue: Store.detrainPct(days: days) ?? 0)
    }

    var body: some View {
        let next = store.nextDayId()
        let first = P.days.first?.id ?? next
        let week = store.week
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Content de te revoir").sectionLabel()
                    Text("\(days) jours sans séance").font(.largeTitle.weight(.heavy))
                    Text("Par où veux-tu reprendre ?").font(.subheadline).foregroundStyle(T.sub)
                    choice(String(localized: "Continuer"), String(localized: "Séance suivante : \(P.day(next).titleL)"), icon: "forward.fill") {
                        onPick(next)
                    }
                    choice(String(localized: "Recommencer le cycle"), String(localized: "Retour à \(P.day(first).titleL), semaine A"), icon: "arrow.counterclockwise") {
                        store.restartCycle()
                        onPick(first)
                    }
                    choice(String(localized: "Choisir une autre séance"), String(localized: "Avec les onglets des jours"), icon: "list.bullet") {
                        onPick("")
                    }
                    if Store.detrainPct(days: days) != nil { detrain(day: P.day(next), week: week) }
                }
                .padding(16)
            }
            .background(T.bg)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Plus tard") { dismiss() } } }
        }
    }

    private func choice(_ t: String, _ sub: String, icon: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.headline).foregroundStyle(T.accent)
                    .frame(width: 40, height: 40).background(Circle().fill(T.accentSoft))
                VStack(alignment: .leading, spacing: 2) {
                    Text(t).font(.headline).foregroundStyle(T.ink)
                    Text(sub).font(.caption).foregroundStyle(T.sub)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(T.sub)
            }
            .padding(14).card()
        }
        .buttonStyle(.plain)
    }

    /// Conseil de baisse des charges : rien ne change sans accord, pourcentage modifiable après 20 semaines
    @ViewBuilder
    private func detrain(day: Day, week: String) -> some View {
        let advices = store.detrainAdvices(day: day, week: week, pct: pct)
        VStack(alignment: .leading, spacing: 10) {
            Text("Conseil pour tes charges").sectionLabel()
            let n = max(1, days / 14)
            Text(n > 1 ? String(localized: "Après \(days / 7) semaines d'arrêt, la force baisse un peu. On te conseille de reprendre \(pct) % plus léger, puis de remonter en \(n) séances.")
                       : String(localized: "Après \(days / 7) semaines d'arrêt, la force baisse un peu. On te conseille de reprendre \(pct) % plus léger, puis de remonter en une séance."))
                .font(.subheadline)
            if days >= 140 {
                Stepper(value: $pct, in: 5...60, step: 5) {
                    Text("Réduction : \(pct) %").font(.headline)
                }
                Text("Après une très longue pause, ajuste le pourcentage avant de l'appliquer.").font(.caption).foregroundStyle(T.sub)
            }
            ForEach(advices) { a in
                HStack {
                    Text(P.name(a.ex)).font(.subheadline)
                    Spacer()
                    Text("\(nf(a.from)) → \(nf(a.to)) kg").font(.subheadline.monospacedDigit().bold()).foregroundStyle(T.accent)
                }
            }
            if applied {
                Label("Charges baissées pour aujourd'hui. Tu peux toujours les modifier.", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.bold()).foregroundStyle(T.ok)
            } else if !advices.isEmpty {
                VStack(spacing: 8) {
                    Button("Appliquer le conseil") {
                        store.applyDetrain(advices, day: day.id, week: week, days: days)
                        applied = true
                        Haptics.success()
                    }
                    .buttonStyle(PrimaryButton())
                    Button("Garder mes charges") { applied = false; dismiss() }.buttonStyle(SecondaryButton())
                }
            }
            Text("Basé sur les études sur l'arrêt de l'entraînement : presque aucune perte les 3-4 premières semaines, puis environ 2 % par semaine.")
                .font(.caption).foregroundStyle(T.sub)
        }
        .padding(16).card()
    }
}
