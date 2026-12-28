import SwiftUI

@Observable
final class UIState {
    var tab = 0
    var reward: RewardEvent?
    /// Fin de séance : les XP qui montent, puis le disque de la semaine s'il est gagné
    var fin: BilanXP?
    var disque: DisqueGagne?
    var disqueEnAttente: DisqueGagne?
    /// Séance dont le résumé vient après les récompenses
    var resume: LogItem?
    /// Bandeau d'exercice validé / d'étape terminée
    var banner: Banner?
    /// « Étape retirée · Annuler »
    var annulation: Annulation?
    var showProfile = false
    var showMemo = false
    /// Charges à renseigner avant de lancer le coach (« jour|semaine|exercice|format ») et champ à montrer
    var missingKg: Set<String> = []
    var missingFocus: String?
    /// Lancement demandé alors qu'une autre séance est ouverte
    var conflict: CoachStart?
    /// Étape commencée à quitter pour une autre
    var changement: ChangementEtape?
    /// « Fin » touché entre deux étapes : Aujourd'hui demande la confirmation
    var terminer: FeelTarget?
    /// Feuille de la série (pastille de l'en-tête)
    var showSerie = false
    /// La feuille s'ouvre sur la question d'achat (bouton de la notification)
    var acheterGlacon = false
    /// Séance à montrer sur Aujourd'hui (lancée depuis une notification)
    var jour: String?
    /// Écran de série à montrer, et celui qui attend la fin d'une autre récompense
    var serieFete: SerieFete?
    var serieFeteEnAttente: SerieFete?
}

struct RootView: View {
    @Environment(Store.self) private var store
    @State private var engine = CoachEngine.shared
    @State private var ui = UIState()
    @State private var splash = true
    @AppStorage("memoVisible") private var memoVisible = true
    @State private var feelStep: FeelTarget?
    /// Étape à lancer une fois la feuille de fin d'étape fermée
    @State private var aLancer: FeelTarget?
    @State private var summary: LogItem?
    @State private var caloriesCoupees = false

    var body: some View {
        ZStack {
            TabView(selection: $ui.tab) {
                TodayView()
                    .tabItem { Label("Aujourd'hui", systemImage: "figure.strengthtraining.traditional") }
                    .tag(0)
                RanksView()
                    .tabItem { Label("Rangs", systemImage: "trophy.fill") }
                    .tag(1)
                ProgressScreen()
                    .tabItem { Label("Progrès", systemImage: "chart.xyaxis.line") }
                    .tag(2)
            }
            .environment(ui)

            VStack(alignment: .trailing, spacing: 10) {
                Spacer()
                if let a = ui.annulation, !engine.active || engine.minimized {
                    AnnulationBar(annulation: a).environment(ui).padding(.horizontal, 16).transition(.move(edge: .bottom).combined(with: .opacity))
                }
                if engine.active && engine.minimized { MiniCoachBar().padding(.horizontal, 12) }
            }
            .padding(.bottom, 58)

            if let f = ui.fin {
                FinSeanceView(bilan: f) { if ui.fin != nil { ui.fin = nil; suite() } }
                    .transition(.opacity)
                    .zIndex(1.9)
            }
            if let d = ui.disque {
                DisqueGagneView(gain: d) { if ui.disque != nil { ui.disque = nil; suite() } }
                    .transition(.opacity)
                    .zIndex(1.95)
            }
            if let r = ui.reward {
                NouveauNiveauView(event: r) { if ui.reward != nil { ui.reward = nil; suite() } }
                    .transition(.opacity)
                    .zIndex(2)
            }
            if let f = ui.serieFete {
                SerieFeteView(fete: f) { if ui.serieFete != nil { ui.serieFete = nil; suite() } }
                    .environment(store)
                    .transition(.opacity)
                    .zIndex(2.1)
            }
            // Bandeau en haut : n'intercepte aucun toucher, la page reste utilisable dessous
            if let b = ui.banner {
                VStack {
                    BannerView(banner: b).id(b.id).padding(.top, 6)
                    Spacer()
                }
                .allowsHitTesting(false)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(1.5)
                .task(id: b.id) {
                    try? await Task.sleep(for: .seconds(b.seconds))
                    if ui.banner?.id == b.id { ui.banner = nil }
                }
            }
            if let p = Essai.shared.phase, p != .accueil {
                EssaiView(phase: p) { vraieSeance() }.transition(.opacity).zIndex(2.5)
            }
            if splash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(3)
            }
        }
        .animation(.easeOut(duration: 0.3), value: splash)
        .animation(.easeOut(duration: 0.25), value: ui.reward)
        .animation(.easeOut(duration: 0.25), value: ui.fin)
        .animation(.easeOut(duration: 0.25), value: ui.disque)
        .animation(.easeOut(duration: 0.25), value: ui.serieFete)
        // Le coach démarre : on ne revient plus en arrière
        .onChange(of: engine.active) { _, a in if a { ui.annulation = nil } }
        .sheet(isPresented: Binding(get: { ui.showSerie }, set: { ui.showSerie = $0 })) {
            SerieSheet().environment(store).environment(ui).presentationDetents([.large])
        }
        // Bouton touché dans la notification de la flamme
        .onChange(of: store.ouverture, initial: true) { _, o in
            guard let o else { return }
            store.ouverture = nil
            ui.tab = 0
            if o == .glacon {
                // Le coach plein écran se referme d'abord : iOS n'ouvre pas une feuille pendant ce temps
                let attente = engine.active && !engine.minimized ? 0.7 : 0
                engine.minimized = true
                ui.acheterGlacon = true
                DispatchQueue.main.asyncAfter(deadline: .now() + attente) { ui.showSerie = true }
                return
            }
            // La séance suivante, jamais celle d'hier encore affichée
            guard store.openSession() == nil else { return }
            let day = P.day(store.nextDayId())
            ui.jour = day.id
            launchCoach(store: store, ui: ui, day: day, week: store.week, block: 0)
        }
        .animation(.spring(duration: 0.35), value: ui.banner)
        .animation(.snappy, value: engine.minimized)
        // Une séance ne reste jamais ouverte plus de 6 h : enregistrée et fermée automatiquement
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                if engine.active, !engine.free, !store.draft(engine.dayId, engine.week).isOpen() {
                    engine.quit(auto: true)
                    store.closeStaleDrafts()
                } else if !engine.active {
                    store.closeStaleDrafts()
                }
            }
        }
        .fullScreenCover(isPresented: Binding(get: { engine.active && !engine.minimized }, set: { if !$0 && engine.active { engine.minimized = true } })) {
            CoachView().environment(store)
        }
        .fullScreenCover(item: $feelStep, onDismiss: {
            guard let f = aLancer else { return }
            aLancer = nil
            launchCoach(store: store, ui: ui, day: P.day(f.day), week: f.week, block: f.block)
        }) { f in
            FinEtapeSheet(target: f, ui: ui, ressenti: { showStepReward(f, xp: $0) }, terminer: { feelStep = nil; ui.tab = 0; ui.terminer = f }) { i in
                aLancer = i.map { FeelTarget(day: f.day, week: f.week, block: $0) }
                feelStep = nil
            }
            .environment(store)
        }
        .sheet(isPresented: $caloriesCoupees) { CaloriesCoupees() }
        .sheet(item: $summary, onDismiss: suite) { l in
            SessionSummarySheet(log: l).environment(store)
        }
        .onChange(of: engine.finished) { _, v in
            guard let i = v else { return }
            engine.finished = nil
            feelStep = FeelTarget(day: engine.dayId, week: engine.week, block: i)
        }
        .onChange(of: engine.arretee) { _, v in
            guard let e = v else { return }
            engine.arretee = nil
            Haptics.tap()
            let d = store.draft(engine.dayId, engine.week)
            let titre = !e.gardee ? String(localized: "Étape \(e.block + 1) effacée")
                : d.gardees.contains(e.block) ? String(localized: "Étape \(e.block + 1) gardée en partie") : String(localized: "Étape \(e.block + 1) gardée")
            ui.banner = Banner(title: titre, detail: L("La séance continue"), earned: false, icone: e.gardee && d.gardees.contains(e.block) ? "minus" : "checkmark")
        }
        .onChange(of: engine.ended) { _, v in
            guard let l = v else { return }
            engine.ended = nil
            Relances.reschedule(store)
            var copie = store.data
            copie.tempo = Tempo.echantillons()
            copie.reglages = Reglages.lire()
            Sauvegarde.write(copie)
            saveToHealth(l)
            // Série avant et après cette séance : écran de série si elle garde la semaine, change de palier ou rallume la braise
            ui.serieFeteEnAttente = SerieFete.entre(store.serieAvant(l), store.serie)
            ui.disqueEnAttente = store.disqueGagne(l)
            ui.resume = l
            if let b = store.bilan(l) { ui.fin = b } else { suite() }
        }
        .task {
            RankArt.preload()
            // Premier lancement, ou niveau recalculé plus bas (nouvelles règles d'XP) : repart du niveau actuel
            let lv = store.progression.level
            if store.data.seenLevel == 0 || store.data.seenLevel > lv {
                store.data.seenLevel = lv
                store.save()
            }
            store.choisirDefi()
            // Lus avant l'attente : les écrans dessous les consomment
            let occupe = store.needsReturnPrompt || store.ouverture != nil
            engine.cleanUpActivities()
            try? await Task.sleep(nanoseconds: Store.isUITest ? 300_000_000 : 1_000_000_000)
            splash = false
            // Séance d'un autre jour clôturée automatiquement : résumé montré une fois
            resumeAuto()
            Essai.shared.proposer(si: !occupe && summary == nil && store.openSession() == nil && !engine.active && !ui.showSerie && !ui.showProfile)
        }
        .onChange(of: store.data.summary) { if !splash { resumeAuto() } }
        // Essai guidé : « Aujourd'hui » montre « Démarrer » ; s'il n'y est pas (repos, séance faite ou en cours), on passe à la suite
        .onChange(of: Essai.shared.phase) { _, p in
            guard p == .accueil else { return }
            ui.tab = 0
            Task {
                try? await Task.sleep(for: .seconds(0.8))
                if Essai.shared.phase == .accueil, !Essai.shared.cibleVue { Essai.shared.suite() }
            }
        }
    }

    /// Après une séance, un écran à la fois : XP, nouveau niveau, disque de la semaine, résumé, puis la flamme
    private func suite() {
        celebrateIfLevelUp(store, ui)
        guard ui.reward == nil else { return }
        if let d = ui.disqueEnAttente { ui.disqueEnAttente = nil; ui.disque = d }
        else if let l = ui.resume { ui.resume = nil; summary = l }
        else if let f = ui.serieFeteEnAttente { ui.serieFeteEnAttente = nil; ui.serieFete = f }
        else if Sante.shared.alerterCalories() { caloriesCoupees = true }
    }

    /// Fin de l'essai : la vraie séance du jour, sauf si une séance est déjà ouverte ou faite
    private func vraieSeance() {
        ui.tab = 0
        guard store.openSession() == nil else { return }
        let day = P.day(store.nextDayId())
        ui.jour = day.id
        launchCoach(store: store, ui: ui, day: day, week: store.week, block: 0)
    }

    /// Étape terminée avec le coach : bandeau avec l'XP gagnée, ou la raison s'il n'y en a pas
    private func showStepReward(_ f: FeelTarget, xp: Int) {
        let reason: String? = xp > 0 ? nil : store.draft(f.day, f.week).rewarded.contains(f.block) ? L("XP de cette étape déjà gagnés") : (store.xpCapped() ? L("déjà 2 séances récompensées en 24 h") : L("étape faite trop vite"))
        let day = P.day(f.day), blocks = day.blocks(f.week)
        let records = f.block < blocks.count
            ? store.newRecords(blocks[f.block], fmt: P.fmt(blocks[f.block], upper: day.upper, week: f.week), store.draft(f.day, f.week)) : []
        ui.celebrate(.step(f.block, xp: xp, reason: reason, records: records))
    }

    /// Séance fermée toute seule : son résumé, une fois, et ce qui manque dans Santé (tout si iOS avait fermé l'app, le vélo sinon)
    private func resumeAuto() {
        guard let id = store.data.summary else { return }
        store.data.summary = nil
        store.save()
        guard let l = store.log(id) else { return }
        saveToHealth(l)
        ui.disqueEnAttente = store.disqueGagne(l)
        summary = l
    }

    private func saveToHealth(_ l: LogItem) {
        guard Sante.enabled, let s = l.start, let e = l.end else { return }
        // Vélo compté : son propre entraînement « Vélo » (aussi après un entraînement en direct)
        for x in l.entries {
            let m = Series.minutes(x, in: l)
            // À son heure réelle (fin de l'étape chronométrée) ; sinon, en fin de séance
            let end = l.timing?.first { $0.step == x.step }?.end ?? e
            if m > 0 { Task { await Sante.shared.saveBike(end: end, minutes: m, kcal: x.kcal, estimation: store.caloriesVelo(x.fmt == "cardioF", m), km: x.km, logId: l.id) } }
        }
        let bikes = Sante.pauses(l)
        // L'entraînement en direct a déjà écrit la séance
        if l.live == true { return }
        let d = P.day(l.day)
        Task { _ = await Sante.shared.saveWorkout(start: s, end: e, bikes: bikes, title: "\(d.nameL) · \(d.titleL)", logId: l.id, fmts: l.entries.map(\.fmt), kg: store.latestKg) }
    }
}

/// Montre la récompense d'une séance enregistrée : nouveau niveau et éventuellement nouveau rang.
func celebrateIfLevelUp(_ store: Store, _ ui: UIState) {
    let p = store.progression
    guard p.level > store.data.seenLevel else { return }
    let avant = max(store.data.seenLevel, 1), oldRank = Ranks.rank(forLevel: avant)
    store.data.seenLevel = p.level
    store.save()
    ui.reward = RewardEvent(avant: avant, level: p.level, newRank: p.rank > oldRank ? p.rank : nil)
}

struct SplashView: View {
    @State private var ring: CGFloat = 0
    @State private var pop = false
    @State private var word = false
    var body: some View {
        ZStack {
            T.accent.ignoresSafeArea()
            VStack(spacing: 22) {
                ZStack {
                    Circle().stroke(.white.opacity(0.28), lineWidth: 10)
                    Circle().trim(from: 0, to: ring)
                        .stroke(.white, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: "dumbbell.fill")
                        .font(.system(size: 54, weight: .bold))
                        .foregroundStyle(.white)
                        .scaleEffect(pop ? 1 : 0.4)
                        .opacity(pop ? 1 : 0)
                }
                .frame(width: 140, height: 140)
                Text("MUSCU 3/7")
                    .font(T.display(40))
                    .tracking(5)
                    .foregroundStyle(.white)
                    .opacity(word ? 1 : 0)
                    .offset(y: word ? 0 : 8)
            }
        }
        .accessibilityLabel("Muscu 3/7")
        .onAppear {
            withAnimation(.easeInOut(duration: 0.55)) { ring = 0.75 }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.55).delay(0.2)) { pop = true }
            withAnimation(.easeOut(duration: 0.3).delay(0.45)) { word = true }
        }
    }
}
