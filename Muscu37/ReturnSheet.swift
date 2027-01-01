import SwiftUI

// MARK: Retour après une pause

struct ReturnSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let days: Int
    let onPick: (String) -> Void
    @State private var conseil = false
    @State private var applied = false

    var body: some View {
        let next = store.nextDayId()
        let first = P.days.first?.id ?? next
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    TitreFenetre(avant: String(localized: "Content de te revoir"), titre: String(localized: "\(days) jours sans séance"),
                                 texte: String(localized: "Par où veux-tu reprendre ?"))
                    VStack(spacing: 0) {
                        choice(String(localized: "Continuer"), String(localized: "Séance suivante : \(P.day(next).titleL)"), icon: "arrow.right", rouge: true) {
                            onPick(next)
                        }
                        Divider()
                        choice(String(localized: "Recommencer le cycle"), String(localized: "Retour à \(P.day(first).titleL), semaine A"), icon: "arrow.counterclockwise") {
                            store.restartCycle()
                            onPick(first)
                        }
                        Divider()
                        choice(String(localized: "Choisir une autre séance"), String(localized: "Avec les onglets des jours"), icon: "list.bullet") {
                            onPick("")
                        }
                    }
                    .padding(.horizontal, 16).card()
                    if let pct = Store.detrainPct(days: days), !store.detrainAdvices(day: P.day(store.nextDayId()), week: store.week, pct: pct).isEmpty { charges(pct).padding(.horizontal, 16).card() }
                }
                .padding(.horizontal, 20).padding(.bottom, 20)
            }
            .background(T.bg)
            .croix { dismiss() }
            .retourGlisse()
            .sheet(isPresented: $conseil) { ReductionSheet(days: days) { applied = true }.environment(store) }
        }
    }

    private func choice(_ t: String, _ sub: String, icon: String, rouge: Bool = false, action: @escaping () -> Void) -> some View {
        Button {
            action()
            dismiss()
        } label: { ligne(t, sub, icon, rouge: rouge) }
        .buttonStyle(Nu())
    }

    /// Conseil de baisse des charges : il s'ouvre à part, rien ne change sans accord
    @ViewBuilder private func charges(_ pct: Int) -> some View {
        if applied {
            Label("Charges baissées pour aujourd'hui. Tu peux toujours les modifier.", systemImage: "checkmark.circle.fill")
                .font(.subheadline.bold()).foregroundStyle(T.ok).padding(.vertical, 14).frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        } else {
            Button { conseil = true } label: {
                ligne(L("Plus léger aujourd'hui ?"), String(localized: "Après \(days) jours d'arrêt : environ \(pct) % de moins"), "arrow.down")
            }
            .buttonStyle(Nu()).accessibilityIdentifier("charges-reduites")
        }
    }

    private func ligne(_ t: String, _ sub: String, _ icon: String, rouge: Bool = false) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.callout.weight(.semibold)).foregroundStyle(rouge ? T.accent : T.ink)
                .frame(width: 36, height: 36).background(Circle().fill(rouge ? T.accentSoft : T.line))
            VStack(alignment: .leading, spacing: 2) {
                Text(t).font(.headline).foregroundStyle(T.ink)
                Text(sub).font(.subheadline).foregroundStyle(T.sub)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(hex: 0xB4B4B9))
        }
        .padding(.vertical, 12).frame(minHeight: 72).contentShape(Rectangle())
    }
}

/// Chaque charge, avant et après ; le pourcentage se règle après 20 semaines d'arrêt
struct ReductionSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let days: Int
    let applique: () -> Void
    @State private var pct: Int

    init(days: Int, applique: @escaping () -> Void) {
        self.days = days
        self.applique = applique
        _pct = State(initialValue: Store.detrainPct(days: days) ?? 0)
    }

    var body: some View {
        let day = P.day(store.nextDayId()), week = store.week
        let advices = store.detrainAdvices(day: day, week: week, pct: pct)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    TitreFenetre(avant: String(localized: "Après \(days) jours d'arrêt"), titre: String(localized: "Reprends plus léger"),
                                 texte: String(localized: "La force baisse un peu après \(days / 7) semaines. Elle revient en quelques séances."))
                    if !advices.isEmpty {
                        VStack(spacing: 0) {
                            ForEach(advices) { a in
                                if a.id != advices.first?.id { Divider() }
                                ligne(a)
                            }
                        }
                        .padding(.horizontal, 16).card()
                    }
                    reduction
                    notes
                }
                .padding(.horizontal, 20).padding(.bottom, 20)
            }
            .background(T.bg)
            .safeAreaInset(edge: .bottom, spacing: 0) { if !advices.isEmpty { boutons(advices, day.id, week) } }
            .croix { dismiss() }
            .retourGlisse()
        }
    }

    private func ligne(_ a: Advice) -> some View {
        HStack(spacing: 10) {
            Text(P.name(a.ex)).font(.callout.weight(.semibold)).foregroundStyle(T.ink).frame(maxWidth: .infinity, alignment: .leading)
            Text(nf(a.from) + " kg").foregroundStyle(T.sub)
            Image(systemName: "arrow.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(hex: 0xB4B4B9))
            Text(nf(a.to) + " kg").fontWeight(.heavy).foregroundStyle(T.ink)
        }
        .font(.callout.monospacedDigit()).padding(.vertical, 8).frame(minHeight: 58)
        .accessibilityElement(children: .combine)
    }

    private var reduction: some View {
        HStack {
            Text("Réduction").font(.body.weight(.semibold)).foregroundStyle(T.ink)
            Spacer()
            if days >= 140 { Pas(nom: "Réduction", valeur: $pct, bornes: 5...60, cran: 5, texte: String(localized: "\(pct) %"), id: "reduction") }
            else { Text("\(pct) %").font(.callout.weight(.bold)).foregroundStyle(T.ink) }
        }
        .padding(.horizontal, 18).frame(minHeight: 60).card()
    }

    private var notes: some View {
        let n = max(1, days / 14)
        return VStack(alignment: .leading, spacing: 6) {
            if days >= 140 { Text("Après une très longue pause, ajuste le pourcentage avant de l'appliquer.") }
            if n > 1 { Text("Ensuite, tes charges remontent en \(n) séances.") } else { Text("Ensuite, tes charges remontent en une séance.") }
            Text("Basé sur les études sur l'arrêt de l'entraînement : presque aucune perte les 3-4 premières semaines, puis environ 2 % par semaine.")
        }
        .font(.footnote).foregroundStyle(T.sub).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
    }

    private func boutons(_ advices: [Advice], _ day: String, _ week: String) -> some View {
        VStack(spacing: 10) {
            Button("Appliquer le conseil") {
                store.applyDetrain(advices, day: day, week: week, days: days)
                Haptics.success()
                applique()
                dismiss()
            }
            .buttonStyle(PrimaryButton()).accessibilityIdentifier("appliquer-reduction")
            Button("Garder mes charges") { dismiss() }.buttonStyle(SecondaryButton())
        }
        .padding(.horizontal, 20).padding(.vertical, 12).background(T.bg)
    }
}
