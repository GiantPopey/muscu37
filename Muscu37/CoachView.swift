import SwiftUI
import UIKit

/// Coach plein écran, façon app Horloge : anneau fluide, Pause, +15 s, décompte des 5 dernières secondes.
struct CoachView: View {
    @Environment(Store.self) private var store
    @State private var engine = CoachEngine.shared
    @State private var showMemo = false
    @State private var showEnd = false
    @State private var confirmAbandon = false
    @State private var muscles: String?
    /// Série touchée dans la barre en segments
    @State private var picked: Int?
    /// Glisser vers le bas réduit le coach (comme la flèche en haut à gauche)
    @State private var drag: CGFloat = 0

    var body: some View {
        let s = engine.step
        ZStack {
            T.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Button { engine.minimized = true } label: {
                        Image(systemName: "chevron.down").font(.headline.bold())
                            .frame(width: 44, height: 44).background(Circle().fill(T.card))
                    }
                    .foregroundStyle(T.ink)
                    .accessibilityLabel("Réduire le coach")
                    .accessibilityIdentifier("fermer-coach")
                    Spacer()
                    // Navigation entre les séries : barre en segments juste en dessous et glisser à gauche ou à droite
                    VStack(spacing: 2) {
                        Text(engine.free ? String(localized: "Minuteur") : (engine.inWarmup ? String(localized: "Échauffement") : String(localized: "Étape \(engine.blockIndex + 1) · \(min(engine.at + 1, engine.steps.count))/\(engine.steps.count)")))
                            .sectionLabel()
                        if !engine.free { SessionClock(dayId: engine.dayId, week: engine.week) }
                    }
                    Spacer()
                    Button { showMemo = true } label: {
                        Text("?").font(.title3.weight(.heavy)).frame(width: 44, height: 44).background(Circle().fill(T.card))
                    }
                    .foregroundStyle(T.ink)
                    .accessibilityLabel("Mémo de la méthode")
                    if !engine.free {
                        Button("Terminer") { showEnd = true }
                            .font(.subheadline.weight(.heavy))
                            .padding(.horizontal, 12).frame(height: 44)
                            .background(Capsule().fill(T.card))
                            .foregroundStyle(T.accent)
                            .accessibilityIdentifier("terminer-coach")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                // Une case par série : faites, en cours, à faire ; toucher une case pour la consulter
                StepProgressBar { if !engine.free { picked = $0 } }
                    .padding(.horizontal, 16).padding(.top, 10)

                Spacer(minLength: 10)
                if let s {
                    if s.work { workView(s) } else { restView(s) }
                }
                Spacer(minLength: 10)

                if engine.inWarmup {
                    Button("Passer l'échauffement") { engine.skipWarmup() }
                        .font(.subheadline.weight(.bold)).foregroundStyle(T.accent)
                        .padding(.bottom, 10)
                        .accessibilityIdentifier("passer-echauffement")
                }

                if engine.isRest {
                    HStack {
                        circleButton(engine.free ? String(localized: "Annuler") : String(localized: "Réduire"), fg: T.ink, bg: Color(hex: 0xE4E4E0)) {
                            if engine.free { engine.quit() } else { engine.minimized = true }
                        }
                        .accessibilityIdentifier("annuler")
                        Spacer()
                        Button("+15 s") { engine.addTime(15) }
                            .font(.headline.bold())
                            .padding(.horizontal, 18).frame(height: 44)
                            .background(Capsule().fill(T.card))
                            .foregroundStyle(T.ink)
                        Spacer()
                        circleButton(engine.isPaused ? String(localized: "Reprendre") : String(localized: "Pause"), fg: T.accent, bg: T.accentSoft) { engine.togglePause() }
                            .accessibilityIdentifier("pause")
                    }
                    .padding(.horizontal, 26)
                    .padding(.bottom, 16)
                }

                // Pendant l'échauffement, seul « Passer l'échauffement » (plus haut) : pas de « Passer le repos »
                if !engine.inWarmup {
                    Button {
                        Haptics.tap()
                        engine.advance()
                    } label: {
                        Text(engine.isRest ? String(localized: "Passer le repos") : String(localized: "Fait"))
                    }
                    .buttonStyle(PrimaryButton(color: engine.isRest ? T.ink : T.accent))
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
                    .accessibilityIdentifier(engine.isRest ? "passer" : "fait")
                }
            }
        }
        .offset(y: drag)
        .gesture(
            DragGesture(minimumDistance: 24)
                .onChanged { v in
                    guard !engine.free, v.translation.height > 0, abs(v.translation.height) > abs(v.translation.width) else { return }
                    drag = v.translation.height
                }
                .onEnded { v in
                    let w = v.translation.width, h = v.translation.height
                    if !engine.free && abs(w) > abs(h) * 1.5 && abs(w) > 60 {
                        // Glisser vers la gauche : série suivante ; vers la droite : série précédente
                        if let i = engine.neighbourWork(forward: w < 0) { Haptics.tap(); withAnimation(.snappy) { engine.jump(to: i) } }
                    } else if !engine.free && (drag > 140 || v.predictedEndTranslation.height > 400) {
                        engine.minimized = true
                    }
                    withAnimation(.snappy) { drag = 0 }
                }
        )
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .sheet(isPresented: $showMemo) { MemoView() }
        .sheet(item: Binding(get: { picked.map { SkinID(id: String($0)) } }, set: { picked = $0.flatMap { Int($0.id) } })) { p in
            SeriesSheet(index: Int(p.id) ?? 0).presentationDetents([.height(260)])
        }
        .sheet(item: Binding(get: { muscles.map { SkinID(id: $0) } }, set: { muscles = $0?.id })) { m in
            MuscleSheet(ex: m.id).environment(store)
        }
        .confirmationDialog("Terminer la séance ?", isPresented: $showEnd, titleVisibility: .visible) {
            Button("Terminer et enregistrer") { engine.finishSession() }
            Button("Abandonner sans enregistrer", role: .destructive) { confirmAbandon = true }
            Button("Continuer la séance", role: .cancel) {}
        } message: {
            Text("Les séries faites sont enregistrées. La série en cours ne compte pas.")
        }
        .alert("Abandonner la séance ?", isPresented: $confirmAbandon) {
            Button("Abandonner", role: .destructive) { engine.abandonSession() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Rien de cette séance ne sera enregistré.")
        }
    }

    private func workView(_ s: Step) -> some View {
        VStack(spacing: 12) {
            if ExerciseAnimation.available(s.ex) {
                ExerciseAnimation(ex: s.ex).frame(height: 170)
                    .onTapGesture { muscles = s.ex }
            } else {
                Image(systemName: P.icon(s.ex)).font(.system(size: 40)).foregroundStyle(T.accent)
            }
            Text(P.name(s.ex)).font(T.display(40)).textCase(.uppercase).multilineTextAlignment(.center)
                .lineLimit(2).minimumScaleFactor(0.6).padding(.horizontal, 20)
            Text(s.label).font(.system(size: 30, weight: .bold)).foregroundStyle(T.ink).multilineTextAlignment(.center)
                .padding(.horizontal, 16)
            let k = s.ex + "|" + currentFmt()
            let kg = s.kg ?? store.draft(engine.dayId, engine.week).kg[k] ?? store.startKg(s.ex, currentFmt())
            if let kg { Text("\(nf(kg)) kg").font(.title2.weight(.semibold).monospacedDigit()).foregroundStyle(T.sub) }
            if Anatomy.known(s.ex) {
                Button { muscles = s.ex } label: {
                    Label("Muscles travaillés", systemImage: "figure.arms.open").font(.subheadline.weight(.bold))
                }
                .foregroundStyle(T.accent)
            }
            if !s.warm { repsDots(s) }
        }
    }

    private func restView(_ s: Step) -> some View {
        VStack(spacing: 8) {
            // Ce qui se passe maintenant en gros (repos, échauffement) ; la suite en petit, pour ne pas croire que l'exercice dure
            Text(engine.free ? String(localized: "Minuteur") : s.label).font(T.display(44)).textCase(.uppercase)
                .foregroundStyle(T.accent).lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 20)
            if let n = engine.nextWork {
                Text(String(localized: "Ensuite : ") + P.name(n.ex) + " · " + n.label)
                    .font(.subheadline.weight(.bold)).foregroundStyle(T.ink)
                    .multilineTextAlignment(.center).lineLimit(2).padding(.horizontal, 24)
            }
            TimelineView(.animation(paused: engine.isPaused)) { tl in
                let left = engine.remaining(tl.date)
                let frac = left / max(engine.restTotal, 1)
                // Décompte des 5 dernières secondes : le chiffre bat à chaque seconde
                let beat = left > 0 && left <= 5 ? 1 + 0.12 * max(0, (left - left.rounded(.down)) * 2 - 1) : 1
                let ring: CGFloat = engine.inWarmup ? 220 : 290
                ZStack {
                    Circle().stroke(Color(hex: 0xE4E4E0), lineWidth: 9)
                    Circle().trim(from: 0, to: CGFloat(min(max(frac, 0), 1)))
                        .stroke(T.accent, style: StrokeStyle(lineWidth: left <= 5 && left > 0 ? 12 : 9, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 6) {
                        Text(mmss(left)).font(.system(size: engine.inWarmup ? 64 : 80, weight: left <= 5 && left > 0 ? .semibold : .thin).monospacedDigit())
                            .foregroundStyle(left <= 5 && left > 0 ? T.accent : T.ink)
                            .scaleEffect(beat)
                        if let e = engine.end {
                            Label(e.formatted(date: .omitted, time: .shortened), systemImage: "bell.fill")
                                .font(.subheadline).foregroundStyle(T.sub)
                        } else if engine.isPaused {
                            Text("En pause").font(.subheadline.bold()).foregroundStyle(T.accent)
                        }
                    }
                }
                .frame(width: ring, height: ring)
            }
            .padding(.top, 10)
            // Échauffement libre : des idées, pas un programme imposé
            if engine.inWarmup && !engine.warmTips.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(engine.warmTips, id: \.self) { t in
                        Label(t, systemImage: "checkmark.circle").font(.subheadline).foregroundStyle(T.ink)
                    }
                }
                .padding(14).frame(maxWidth: .infinity, alignment: .leading).card()
                .padding(.horizontal, 20).padding(.top, 6)
                .accessibilityIdentifier("conseils-echauffement")
            }
        }
    }

    /// Pastilles 3-4-5-6-7 du cycle en cours
    @ViewBuilder
    private func repsDots(_ s: Step) -> some View {
        if let n = Int(s.label.split(separator: " ").first ?? ""), [3, 4, 5, 6, 7].contains(n), !s.label.contains("/") {
            HStack(spacing: 8) {
                ForEach([3, 4, 5, 6, 7], id: \.self) { r in
                    // Toucher un chiffre : aller à cette série du cycle (refaire une série déjà faite, par exemple)
                    Button {
                        if let i = engine.cycleStep(reps: r) { Haptics.tap(); withAnimation(.snappy) { engine.jump(to: i) } }
                    } label: {
                        Text("\(r)").font(T.display(20))
                            .frame(width: 42, height: 42)
                            .background(Circle().fill(r < n ? Color(hex: 0xE4E4E0) : (r == n ? T.card : .clear)))
                            .overlay(Circle().strokeBorder(r == n ? T.accent : Color(hex: 0xD6D6D1), lineWidth: 2))
                            .foregroundStyle(r == n ? T.accent : T.sub)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(r == n)
                    .accessibilityLabel(Text("\(r) répétitions"))
                    .accessibilityHint(r < n ? Text("Refaire cette série") : Text("Aller à cette série"))
                    .accessibilityIdentifier("reps-\(r)")
                }
            }
            .padding(.top, 8)
        }
    }

    private func circleButton(_ t: String, fg: Color, bg: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(fg)
                .frame(width: 84, height: 84)
                .background(Circle().fill(bg))
                .overlay(Circle().strokeBorder(bg, lineWidth: 2).padding(-5))
        }
        .buttonStyle(.plain)
    }

    private func currentFmt() -> String {
        let d = P.day(engine.dayId)
        let b = d.blocks(engine.week)
        guard engine.blockIndex < b.count else { return "37" }
        return P.fmt(b[engine.blockIndex], upper: d.upper, week: engine.week)
    }
}

/// Mémo de la méthode, lisible en un coup d'œil
/// Durée de la séance depuis son début
struct SessionClock: View {
    @Environment(Store.self) private var store
    let dayId: String
    let week: String
    var body: some View {
        if let start = store.draft(dayId, week).started {
            TimelineView(.periodic(from: .now, by: 1)) { tl in
                Label(hms(tl.date.timeIntervalSince(start)), systemImage: "stopwatch")
                    .font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(T.sub)
            }
        }
    }
}

func hms(_ t: TimeInterval) -> String {
    let s = max(0, Int(t))
    let h = s / 3600, m = (s % 3600) / 60, r = s % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, r) : String(format: "%d:%02d", m, r)
}

struct MemoView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("La méthode 3/7").font(T.display(48)).textCase(.uppercase)
                    Text("Beaucoup de répétitions avec très peu de repos : plus de travail utile en moins de temps.")
                        .foregroundStyle(Color(hex: 0x3A3A3C))
                    card(L("1 · Un cycle 3/7")) {
                        HStack(alignment: .bottom, spacing: 10) {
                            ForEach([3, 4, 5, 6, 7], id: \.self) { n in
                                VStack(spacing: 4) {
                                    Text("\(n)").font(T.display(22))
                                    RoundedRectangle(cornerRadius: 8).fill(T.accent).frame(height: CGFloat(n * 12))
                                }
                            }
                        }
                        .frame(height: 120, alignment: .bottom)
                        Text("5 séries de **3, 4, 5, 6 puis 7** répétitions, **même charge**, **15 s** de repos entre chaque. Soit 25 répétitions.")
                    }
                    card(L("2 · Une étape superset")) {
                        ForEach(Array([(L("≈ 2 min"), L("Cycle 1 · exercice A"), 0), ("30 s", L("Change de poste"), 2), (L("≈ 2 min"), L("Cycle 1 · exercice B"), 1),
                                       (L("2 min 30"), L("Repos"), 2), (L("≈ 2 min"), L("Cycle 2 · exercice A"), 0), ("30 s", L("Change de poste"), 2),
                                       (L("≈ 2 min"), L("Cycle 2 · exercice B"), 1)].enumerated()), id: \.offset) { _, r in
                            HStack(spacing: 10) {
                                Text(r.0).font(.caption.bold()).foregroundStyle(T.sub).frame(width: 64, alignment: .trailing)
                                Text(r.1).font(.subheadline.bold())
                                    .padding(.horizontal, 12).padding(.vertical, 7)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(r.2 == 0 ? T.accentSoft : (r.2 == 1 ? T.ink : T.line)))
                                    .foregroundStyle(r.2 == 0 ? T.accentDark : (r.2 == 1 ? .white : Color(hex: 0x3A3A3C)))
                            }
                        }
                        Text("On alterne des **cycles complets**, jamais série par série.")
                    }
                    card(L("3 · Quelle charge ?")) {
                        Text("≈ 70 % du max").font(T.display(36)).foregroundStyle(T.accent)
                        Text("Une charge que tu pourrais soulever **10 à 12 fois** d'affilée. La série de 7 doit être dure mais propre. Ton ressenti après chaque exercice aide l'app à ajuster.")
                    }
                    card(L("4 · L'étape Force")) {
                        Text("Un exercice lourd en début de séance. Le format alterne chaque semaine :")
                        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                            GridRow { cell("", true); cell(L("Haut"), true); cell(L("Bas"), true) }
                            GridRow { cell(L("Semaine A"), false, bold: true); cell("4 × 5", false, accent: true); cell("4 × 8", false) }
                            GridRow { cell(L("Semaine B"), false, bold: true); cell("4 × 8", false); cell("4 × 5", false, accent: true) }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    card(L("5 · Les repos")) {
                        ForEach(Array([(L("Entre deux séries 3/7"), "15 s"), (L("Changement d'exercice"), "30 s"), (L("Entre deux cycles"), L("2 min 30")),
                                 (L("Force, entre deux séries"), L("1 min 30 à 2 min 30"))].enumerated()), id: \.offset) { _, r in
                            HStack { Text(r.0); Spacer(); Text(r.1).bold().monospacedDigit() }
                            Divider()
                        }
                        Text("Le coach les chronomètre pour toi.").font(.footnote).foregroundStyle(T.sub)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Les règles d'or").font(.caption.weight(.heavy)).tracking(1.2).textCase(.uppercase).foregroundStyle(Color(hex: 0xFF8FA4))
                        ForEach([L("La technique avant la charge."),
                                 L("Pas d'échec volontaire : la dernière série est dure, pas ratée."),
                                 L("On ne monte pas chaque semaine : on monte quand c'est facile plusieurs fois."),
                                 L("Une douleur articulaire ? On saute l'exercice, sans culpabiliser.")], id: \.self) { r in
                            Label(r, systemImage: "checkmark").foregroundStyle(.white)
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 20).fill(T.ink))
                }
                .padding(16)
            }
            .background(T.bg)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fermer") { dismiss() } } }
        }
    }

    private func card<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).sectionLabel()
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(T.card))
    }

    private func cell(_ t: String, _ head: Bool, bold: Bool = false, accent: Bool = false) -> some View {
        Text(t).font(.subheadline.weight(head || bold || accent ? .heavy : .regular))
            .foregroundStyle(accent ? T.accent : T.ink)
            .frame(maxWidth: .infinity, minHeight: 38)
            .background(head ? T.line : T.card)
    }
}

/// Barre de progression de l'étape : la part faite est rouge dès le début et avance pendant les repos
struct StepProgressBar: View {
    @State private var engine = CoachEngine.shared
    /// Version fine pour la mini-barre (pas de zone de toucher)
    var compact = false
    var onPick: (Int) -> Void = { _ in }
    var body: some View {
        // Une case par série (les repos n'ont pas de case) : faite, en cours, à faire
        let works = engine.seriesIndices
        let current = engine.currentSeries
        HStack(spacing: works.count > 16 ? 2 : 3) {
            ForEach(works, id: \.self) { i in
                Capsule()
                    .fill(i < current ? T.ink : (i == current ? T.accent : Color(hex: 0xE4E4E0)))
                    .frame(height: compact ? 3 : (i == current ? 8 : 6))
                    .frame(maxWidth: .infinity, minHeight: compact ? 3 : 28)
                    .contentShape(Rectangle())
                    .onTapGesture { Haptics.tap(); onPick(i) }
                    .accessibilityElement()
                    .accessibilityLabel(engine.steps[i].warm ? Text("Échauffement") : Text(P.name(engine.steps[i].ex) + ", " + engine.steps[i].label))
                    .accessibilityValue(i < current ? Text("Faite") : (i == current ? Text("En cours") : Text("À faire")))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("serie-\(i)")
            }
        }
        .animation(.snappy, value: current)
    }
}

/// Série touchée dans la barre : la consulter, y aller ou la refaire
struct SeriesSheet: View {
    @State private var engine = CoachEngine.shared
    @Environment(\.dismiss) private var dismiss
    let index: Int
    var body: some View {
        let s = engine.steps.indices.contains(index) ? engine.steps[index] : nil
        let current = engine.currentSeries
        let redo = index < current || (index == current && index == engine.at)
        VStack(alignment: .leading, spacing: 12) {
            if let s {
                let status: LocalizedStringKey = index < current ? "Faite" : (index == current ? "En cours" : "À faire")
                Text(status)
                    .font(.caption.weight(.heavy)).textCase(.uppercase)
                    .foregroundStyle(index < current ? T.ok : (index == current ? T.accent : T.sub))
                Text(s.warm ? s.label : P.name(s.ex)).font(T.display(30)).foregroundStyle(T.ink).lineLimit(2).minimumScaleFactor(0.7)
                if s.work { Text(s.label).font(.headline).foregroundStyle(T.ink) }
                Spacer(minLength: 0)
                if redo {
                    // Recommencer cette série précisément : elle ne compte qu'une fois
                    Button { go() } label: { Label("Recommencer cette série", systemImage: "arrow.counterclockwise") }
                        .buttonStyle(PrimaryButton())
                        .accessibilityIdentifier("refaire-serie")
                } else {
                    Button { go() } label: { Label("Aller à cette série", systemImage: "arrow.right") }
                        .buttonStyle(PrimaryButton(color: T.ink))
                        .accessibilityIdentifier("aller-serie")
                }
            }
        }
        .padding(20)
    }

    private func go() {
        Haptics.tap()
        if index == engine.at { engine.restart() } else { engine.jump(to: index) }
        dismiss()
    }
}
