import SwiftUI

/// Récompense à afficher (fin d'étape ou nouveau niveau)
struct RewardEvent: Identifiable, Equatable {
    let id = UUID()
    var xp: Int
    var label: String
    var level: Int?
    var newRank: Int?
}

@Observable
final class UIState {
    var tab = 0
    var reward: RewardEvent?
    var showProfile = false
    var showMemo = false
    /// Charges à renseigner avant de lancer le coach (« jour|semaine|exercice|format ») et champ à montrer
    var missingKg: Set<String> = []
    var missingFocus: String?
    /// Lancement demandé alors qu'une autre séance est ouverte
    var conflict: CoachStart?
}

struct RootView: View {
    @Environment(Store.self) private var store
    @State private var engine = CoachEngine.shared
    @State private var ui = UIState()
    @State private var splash = true
    @AppStorage("memoVisible") private var memoVisible = true
    @State private var feelStep: FeelTarget?
    @State private var summary: LogItem?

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
                if engine.active && engine.minimized { MiniCoachBar().padding(.horizontal, 12) }
            }
            .padding(.bottom, 58)

            // Mémo déplaçable sur tout le pourtour (au-dessus de la barre d'onglets et de la mini-barre)
            if ui.tab == 0 && memoVisible {
                MemoBubble().environment(ui)
                    .padding(.top, 50)
                    .padding(.bottom, engine.active && engine.minimized ? 150 : 70)
                    .transition(.scale.combined(with: .opacity))
            }

            if let r = ui.reward {
                RewardOverlay(event: r) { ui.reward = nil }
                    .transition(.opacity)
                    .zIndex(2)
            }
            if splash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(3)
            }
        }
        .animation(.easeOut(duration: 0.3), value: splash)
        .animation(.easeOut(duration: 0.25), value: ui.reward)
        .animation(.snappy, value: engine.minimized)
        // Une séance ne reste jamais ouverte plus de 6 h : enregistrée et fermée automatiquement
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                if engine.active, !engine.free, !store.draft(engine.dayId, engine.week).isOpen() {
                    engine.quit()
                    store.closeStaleDrafts()
                } else if !engine.active {
                    store.closeStaleDrafts()
                }
            }
        }
        // Profil ouvrable depuis les trois onglets
        .sheet(isPresented: $ui.showProfile) { ProfileView().environment(store).environment(ui) }
        .fullScreenCover(isPresented: Binding(get: { engine.active && !engine.minimized }, set: { if !$0 && engine.active { engine.minimized = true } })) {
            CoachView().environment(store)
        }
        .sheet(item: $feelStep) { f in
            StepFeelSheet(target: f) { xp in
                feelStep = nil
                showStepReward(f, xp: xp)
            }
            .environment(store)
            .presentationDetents([.large])
            .interactiveDismissDisabled()
        }
        .sheet(item: $summary, onDismiss: { celebrateIfLevelUp(store, ui) }) { l in
            SessionSummarySheet(log: l).environment(store)
        }
        .onChange(of: engine.finished) { _, v in
            guard let i = v else { return }
            engine.finished = nil
            feelStep = FeelTarget(day: engine.dayId, week: engine.week, block: i)
        }
        .onChange(of: engine.ended) { _, v in
            guard let l = v else { return }
            engine.ended = nil
            Relances.reschedule(store)
            saveToHealth(l)
            summary = l
        }
        .task {
            RankArt.preload()
            if store.data.seenLevel == 0 {
                store.data.seenLevel = store.progression.level
                store.save()
            }
            engine.cleanUpActivities()
            try? await Task.sleep(nanoseconds: Store.isUITest ? 300_000_000 : 1_000_000_000)
            splash = false
            // Séance d'un autre jour clôturée automatiquement : résumé montré une fois
            if let id = store.data.summary {
                store.data.summary = nil
                store.save()
                summary = store.log(id)
            }
        }
    }

    private func showStepReward(_ f: FeelTarget, xp: Int) {
        guard xp > 0 else { return }
        ui.reward = RewardEvent(xp: xp, label: String(localized: "Étape \(f.block + 1) terminée"), level: nil, newRank: nil)
        SoundKit.shared.reward()
    }

    private func saveToHealth(_ l: LogItem) {
        guard Sante.enabled, let s = l.start, let e = l.end else { return }
        let d = P.day(l.day)
        Task { _ = await Sante.shared.saveWorkout(start: s, end: e, title: "\(d.nameL) · \(d.titleL)") }
    }
}

/// Montre la récompense d'une séance enregistrée : nouveau niveau et éventuellement nouveau rang.
func celebrateIfLevelUp(_ store: Store, _ ui: UIState) {
    let p = store.progression
    guard p.level > store.data.seenLevel else { return }
    let oldRank = Ranks.rank(forLevel: max(store.data.seenLevel, 1))
    store.data.seenLevel = p.level
    store.save()
    let newRank = p.rank > oldRank ? p.rank : nil
    ui.reward = RewardEvent(xp: 0, label: String(localized: "Niveau \(p.level)"), level: p.level, newRank: newRank)
    SoundKit.shared.reward(levelUp: true, rank: newRank != nil)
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
