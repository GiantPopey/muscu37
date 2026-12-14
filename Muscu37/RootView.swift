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
}

struct RootView: View {
    @Environment(Store.self) private var store
    @State private var engine = CoachEngine.shared
    @State private var ui = UIState()
    @State private var splash = true
    @State private var resume: ResumeInfo?
    @State private var feelStep: FeelTarget?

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
        .fullScreenCover(isPresented: Binding(get: { engine.active }, set: { if !$0 { engine.quit() } })) {
            CoachView().environment(store)
        }
        .sheet(item: $resume) { r in
            ResumeSheet(info: r) { resume = nil }
                .environment(store)
                .presentationDetents([.medium, .large])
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
        .onChange(of: engine.finished) { _, v in
            guard let i = v else { return }
            engine.finished = nil
            feelStep = FeelTarget(day: engine.dayId, week: engine.week, block: i)
        }
        .task {
            if store.data.seenLevel == 0 {
                store.data.seenLevel = store.progression.level
                store.save()
            }
            engine.cleanUpActivities()
            try? await Task.sleep(nanoseconds: Store.isUITest ? 300_000_000 : 1_000_000_000)
            splash = false
            if !Store.isUITest, let o = store.openSession() {
                resume = ResumeInfo(day: o.day, week: o.week)
            }
        }
    }

    private func showStepReward(_ f: FeelTarget, xp: Int) {
        guard xp > 0 else { return }
        ui.reward = RewardEvent(xp: xp, label: "Étape \(f.block + 1) terminée", level: nil, newRank: nil)
        SoundKit.shared.reward()
    }
}

/// Montre la récompense d'une séance enregistrée : nouveau niveau et éventuellement nouveau rang.
func celebrateIfLevelUp(_ store: Store, _ ui: UIState) {
    let p = store.progression
    guard p.level > store.data.seenLevel else { return }
    let oldRank = Ranks.rank(forLevel: max(store.data.seenLevel, 1))
    store.data.seenLevel = p.level
    store.save()
    ui.reward = RewardEvent(xp: 0, label: "Niveau \(p.level)", level: p.level, newRank: p.rank > oldRank ? p.rank : nil)
    SoundKit.shared.reward(levelUp: true)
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
