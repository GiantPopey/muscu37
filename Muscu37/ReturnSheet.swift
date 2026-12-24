import SwiftUI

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
            Text("Basé sur les études sur l'arrêt de l'entraînement : presque aucune perte les 3-4 premières semaines, puis environ 2 % par semaine.")
                .font(.caption).foregroundStyle(T.sub)
        }
        .padding(16).card()
    }
}
