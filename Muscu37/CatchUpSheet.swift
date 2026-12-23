import SwiftUI

// MARK: Rattrapage d'une séance restée ouverte

struct CatchUp: Identifiable {
    let id = UUID()
    let day: String
    let week: String
    let away: TimeInterval
    let blocks: [Int]
}

/// « Tu as continué sans l'appli ? » : on coche les étapes faites, dans la limite du temps d'absence.
/// Une étape déclarée rapporte 20 XP, sans bonus « parfait » ni record (sauf effort confirmé par une montre).
struct CatchUpSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let c: CatchUp
    var onSaved: (LogItem?) -> Void
    @State private var picked: Set<Int> = []
    @State private var kg: [String: Double] = [:]
    @State private var busy = false

    var body: some View {
        let d = P.day(c.day)
        let blocks = d.blocks(c.week)
        let draft = store.draft(c.day, c.week)
        let planned = picked.filter { $0 < blocks.count }.map { Store.plannedSecs(blocks[$0], fmt: P.fmt(blocks[$0], upper: d.upper, week: c.week)) }
        let fits = Store.declarable(planned: planned, away: c.away)
        let dur = Duration.seconds(c.away).formatted(.units(allowed: [.hours, .minutes], width: .wide))
        NavigationStack {
            List {
                Section {
                    Text("Ta séance \(d.titleL) est restée ouverte \(dur) sans action. Coche ce que tu as fait sans l'appli, avec tes charges.")
                    Text("Chaque étape cochée rapporte 20 XP.").font(.caption).foregroundStyle(T.sub)
                }
                Section("Étapes non notées") {
                    ForEach(c.blocks.filter { $0 < blocks.count }, id: \.self) { i in
                        let b = blocks[i], f = P.fmt(b, upper: d.upper, week: c.week)
                        VStack(alignment: .leading, spacing: 8) {
                            Toggle(isOn: Binding(get: { picked.contains(i) }, set: { if $0 { picked.insert(i) } else { picked.remove(i) } })) {
                                Text(b.ex.map { P.name(store.actual($0, draft)) }.joined(separator: " + ")).font(.subheadline.weight(.bold))
                            }
                            .accessibilityIdentifier("rattrapage-\(i)")
                            if picked.contains(i) && b.kind != .cardio {
                                ForEach(b.ex, id: \.self) { x in
                                    HStack {
                                        Text(P.name(store.actual(x, draft))).font(.caption).foregroundStyle(T.sub)
                                        Spacer()
                                        TextField("kg", value: Binding<Double?>(get: { kg[x + "|" + f] }, set: { kg[x + "|" + f] = $0.flatMap { Store.clampKg($0) } }),
                                                  format: .number.precision(.fractionLength(0...1)))
                                            .keyboardType(.decimalPad)
                                            .multilineTextAlignment(.trailing)
                                            .font(.body.monospacedDigit().weight(.semibold))
                                            .frame(width: 58).padding(6)
                                            .background(RoundedRectangle(cornerRadius: 8).fill(T.bg))
                                            .accessibilityIdentifier("rattrapage-kg-\(x)")
                                        Text("kg").font(.caption).foregroundStyle(T.sub)
                                    }
                                }
                            }
                        }
                    }
                }
                if !fits {
                    Section {
                        Label("Trop d'étapes pour \(dur) d'absence : décoche-en une.", systemImage: "hourglass")
                            .foregroundStyle(T.accent)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            // Toujours visibles, quelle que soit la longueur de la liste
            .safeAreaInset(edge: .bottom) { boutons.disabled(!fits || busy).opacity(fits ? 1 : 0.4) }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("OK") { hideKeyboard() } }
            }
            .navigationTitle("Tu as continué sans l'appli ?")
            .navigationBarTitleDisplayMode(.inline)
            // Des étapes sont cochées : pas de fermeture par glissement, elles seraient perdues
            .interactiveDismissDisabled(!picked.isEmpty)
            .onAppear {
                for i in c.blocks where i < blocks.count {
                    let f = P.fmt(blocks[i], upper: d.upper, week: c.week)
                    for x in blocks[i].ex {
                        let k = x + "|" + f
                        kg[k] = draft.kg[k] ?? store.startKg(store.actual(x, draft), f)
                    }
                }
            }
        }
    }

    /// Tout est coché : il ne reste qu'à enregistrer
    private var boutons: some View {
        let suite = c.blocks.first { !picked.contains($0) }
        return VStack(spacing: 9) {
            if let suite {
                Button(picked.isEmpty ? L("Reprendre où j'en étais") : String(localized: "Reprendre à l'étape \(suite + 1)")) { save(fin: false) }
                    .buttonStyle(PrimaryButton())
                    .accessibilityIdentifier("rattrapage-continuer")
            }
            Button(busy ? L("Enregistrement…") : L("Terminer et enregistrer")) { save(fin: true) }
                .buttonStyle(PrimaryButton(color: suite == nil ? T.accent : T.ink))
                .accessibilityIdentifier("rattrapage-enregistrer")
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .background(Color(uiColor: .systemGroupedBackground))
    }

    /// fin : la séance est enregistrée ; sinon elle continue, avec les étapes cochées et leurs charges
    private func save(fin: Bool) {
        // Rien de fait pendant l'absence : le coach reprend à sa place, et ce temps est déduit
        guard fin || !picked.isEmpty else { dismiss(); onSaved(nil); return }
        busy = true
        let from = store.draft(c.day, c.week).lastActivity ?? Date().addingTimeInterval(-c.away)
        let chosen = Array(picked)
        Task { @MainActor in
            let confirmed = chosen.isEmpty ? false : await Sante.shared.effortConfirmed(from: from, to: Date())
            store.declare(day: c.day, week: c.week, blocks: chosen, kg: kg, confirmed: confirmed)
            // Des étapes sont cochées : le coach reprend à la première qui reste
            if !chosen.isEmpty { store.data.coach = nil; store.save() }
            let log = fin ? store.finishSession(day: P.day(c.day), week: c.week) : nil
            dismiss()
            onSaved(log)
        }
    }
}
