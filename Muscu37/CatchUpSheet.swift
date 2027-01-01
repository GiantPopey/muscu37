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
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    TitreFenetre(avant: String(localized: "\(d.titleL), ouverte depuis \(dur)"), titre: String(localized: "Tu as continué sans l'appli ?"),
                                 texte: String(localized: "Coche ce que tu as fait. Chaque étape rapporte 20 XP."), croix: false)
                    etapes(d, blocks, draft)
                }
                .padding(.horizontal, 20).padding(.bottom, 20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(T.bg)
            // Toujours visibles, quelle que soit la longueur de la liste
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bas(fits, dur)
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("OK") { hideKeyboard() } }
            }
            .toolbar(.hidden, for: .navigationBar)
            // Des étapes sont cochées : pas de fermeture par glissement, elles seraient perdues
            .interactiveDismissDisabled(!picked.isEmpty)
            .retourGlisse(picked.isEmpty)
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

    private func etapes(_ d: Day, _ blocks: [Block], _ draft: Draft) -> some View {
        VStack(spacing: 0) {
            ForEach(c.blocks.filter { $0 < blocks.count }, id: \.self) { i in
                if i != c.blocks.first { Divider() }
                ligne(i, blocks[i], P.fmt(blocks[i], upper: d.upper, week: c.week), draft)
            }
        }
        .padding(.horizontal, 14).card()
    }

    private func bas(_ fits: Bool, _ dur: String) -> some View {
        VStack(spacing: 10) {
            if !fits {
                Label("Trop d'étapes pour \(dur) d'absence : décoche-en une.", systemImage: "hourglass")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(T.accent).fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: 10) { boutons }.disabled(!fits || busy).opacity(fits ? 1 : 0.4)
        }
        .padding(.horizontal, 20).padding(.vertical, 12).background(T.bg)
    }

    /// Une étape : ses exercices, leur charge à corriger une fois cochée, et l'interrupteur
    private func ligne(_ i: Int, _ b: Block, _ f: String, _ draft: Draft) -> some View {
        let noms = MachinePrise.noms(b, draft), on = picked.contains(i)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(b.ex.enumerated()), id: \.element) { n, x in
                    HStack(spacing: 6) {
                        Text(noms[n]).font(.subheadline.weight(.semibold)).foregroundStyle(T.ink).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading)
                        if on && b.kind != .cardio { charge(x, noms[n], f) }
                    }
                }
            }
            Toggle(noms.joined(separator: " + "), isOn: Binding(get: { on }, set: { v in withAnimation(.snappy) { if v { picked.insert(i) } else { picked.remove(i) } } }))
                .labelsHidden().tint(T.accent).accessibilityIdentifier("rattrapage-\(i)")
        }
        .padding(.vertical, 8).frame(minHeight: 62)
    }

    private func charge(_ x: String, _ nom: String, _ f: String) -> some View {
        HStack(spacing: 4) {
            TextField("kg", value: Binding<Double?>(get: { kg[x + "|" + f] }, set: { kg[x + "|" + f] = $0.flatMap { Store.clampKg($0) } }),
                      format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.callout.monospacedDigit().weight(.semibold))
                .frame(minWidth: 38).fixedSize()
                .accessibilityLabel(Text("Charge de \(nom)"))
                .accessibilityIdentifier("rattrapage-kg-\(x)")
            Text("kg").font(.subheadline).foregroundStyle(T.sub)
        }
        .padding(.horizontal, 8).frame(minHeight: 36)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(hex: 0xF1F1EE)))
    }

    /// Tout est coché : il ne reste qu'à enregistrer, en rouge
    @ViewBuilder private var boutons: some View {
        let fin = Button(busy ? L("Enregistrement…") : L("Terminer et enregistrer")) { save(fin: true) }.accessibilityIdentifier("rattrapage-enregistrer")
        if let suite = c.blocks.first(where: { !picked.contains($0) }) {
            Button(picked.isEmpty ? L("Reprendre où j'en étais") : String(localized: "Reprendre à l'étape \(suite + 1)")) { save(fin: false) }
                .buttonStyle(PrimaryButton())
                .accessibilityIdentifier("rattrapage-continuer")
            fin.buttonStyle(SecondaryButton())
        } else { fin.buttonStyle(PrimaryButton()) }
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
