import SwiftUI

// MARK: Mini-barre du coach réduit (façon lecteur Apple Music)

struct MiniCoachBar: View {
    @State private var engine = CoachEngine.shared

    var body: some View {
        Button { engine.minimized = false } label: {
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
                    Text(engine.free ? String(localized: "Minuteur") : (engine.step?.work == true ? (engine.step?.label ?? "") : String(localized: "Repos")))
                        .font(.caption).foregroundStyle(T.sub).lineLimit(1)
                }
                Spacer(minLength: 6)
                if engine.isRest {
                    TimelineView(.periodic(from: .now, by: 0.5)) { tl in
                        Text(mmss(engine.remaining(tl.date))).font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(T.ink)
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
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.regularMaterial))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(T.line))
            .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Rouvrir le coach")
        .accessibilityIdentifier("mini-coach")
    }
}

// MARK: Bulle du mémo

struct MemoBubble: View {
    @Environment(UIState.self) private var ui
    @AppStorage("memoHintSeen") private var hintSeen = false
    var body: some View {
        HStack(spacing: 8) {
            if !hintSeen {
                Text("Mémo de la méthode")
                    .font(.caption.weight(.heavy)).foregroundStyle(.white)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Capsule().fill(T.ink))
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            }
            Button {
                hintSeen = true
                ui.showMemo = true
            } label: {
                Image(systemName: "questionmark.bubble.fill")
                    .font(.system(size: 24, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(T.accent))
                    .shadow(color: T.accent.opacity(0.35), radius: 10, y: 4)
            }
            .accessibilityLabel("Mémo de la méthode")
            .accessibilityIdentifier("memo")
        }
        .task {
            guard !hintSeen else { return }
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            withAnimation { hintSeen = true }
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
                        stat(log.start.flatMap { s in log.end.map { hms($0.timeIntervalSince(s)) } } ?? "—", String(localized: "durée totale"))
                        stat(log.active.map { hms($0) } ?? "—", String(localized: "temps actif"))
                        stat("\(log.entries.filter { $0.result != "skip" }.count)", String(localized: "exercices"))
                    }
                    if log.auto == true {
                        Text("Tu n'avais pas terminé cette séance : ce qui était fait a été enregistré en partie. Tu peux corriger dans l'historique.")
                            .font(.subheadline).foregroundStyle(T.sub)
                    }
                    ForEach(log.timing ?? [], id: \.step) { t in timingRow(t, day: day) }
                    ForEach(Array(log.entries.enumerated()), id: \.offset) { _, e in
                        HStack {
                            ResultDot(state: e.result).frame(width: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(P.name(e.ex)).font(.subheadline.bold())
                                Text("\(P.fmtLabel(e.fmt)) · \(nf(e.kg)) kg").font(.caption).foregroundStyle(T.sub)
                            }
                            Spacer()
                        }
                    }
                }
                .padding(16)
            }
            .background(T.bg)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Terminé") { dismiss() } } }
        }
    }

    private func stat(_ v: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(v).font(T.display(26)).foregroundStyle(T.ink).monospacedDigit()
            Text(l).font(.caption2.weight(.bold)).textCase(.uppercase).foregroundStyle(T.sub)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12).card()
    }

    private func timingRow(_ t: BlockTiming, day: Day) -> some View {
        let blocks = day.blocks(log.week)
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
            Text("Après \(days / 7) semaines d'arrêt, la force baisse un peu. On te conseille de reprendre \(pct) % plus léger, puis de remonter en \(max(1, days / 14)) séance(s).")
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
                HStack(spacing: 8) {
                    Button("Garder mes charges") { applied = false; dismiss() }.buttonStyle(SecondaryButton())
                    Button("Appliquer le conseil") {
                        store.applyDetrain(advices, day: day.id, week: week, days: days)
                        applied = true
                        Haptics.success()
                    }
                    .buttonStyle(PrimaryButton())
                }
            }
            Text("Basé sur les études sur l'arrêt de l'entraînement : presque aucune perte les 3-4 premières semaines, puis environ 2 % par semaine.")
                .font(.caption).foregroundStyle(T.sub)
        }
        .padding(16).card()
    }
}
