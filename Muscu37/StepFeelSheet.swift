import SwiftUI

// MARK: Ressenti d'une étape terminée avec le coach

struct FeelTarget: Identifiable {
    var id: String { day + week + "\(block)" }
    var day: String
    var week: String
    var block: Int
}

struct StepFeelSheet: View {
    @Environment(Store.self) private var store
    let target: FeelTarget
    let onDone: (Int) -> Void
    @State private var feels: [String: Int] = [:]
    @State private var states: [String: String] = [:]
    /// Cardio, facultatif : calories, résistance, distance affichées par l'appareil
    @State private var cardio = ExRes(state: "ok")

    private var day: Day { P.day(target.day) }
    private var block: Block? {
        let b = day.blocks(target.week)
        return target.block < b.count ? b[target.block] : nil
    }
    /// Résultat proposé, d'après les séries vraiment finies : étape arrêtée avant la fin = « En partie », ou « Non fait » sans aucune série
    private func propose(_ x: String, _ d: Draft) -> ExRes {
        guard let b = block else { return ExRes(state: "ok") }
        return Self.propose(store.actual(x, d), b, index: target.block, d)
    }
    static func propose(_ reel: String, _ b: Block, index: Int, _ d: Draft) -> ExRes {
        if b.kind == .cardio {
            // Vélo arrêté avant la fin : les minutes pédalées
            let m = Store.minutesVelo(d.times, block: index)
            if m >= Int(P.minutes(b)) { return ExRes(state: "ok") }
            var r = ExRes(state: m > 0 ? "part" : "skip")
            r.mins = m > 0 ? m : nil
            return r
        }
        return Store.partial(d.times, block: index, ex: reel, b: b) ?? ExRes(state: "skip")
    }

    var body: some View {
        let fmt = block.map { P.fmt($0, upper: day.upper, week: target.week) } ?? "37"
        let d = store.draft(target.day, target.week)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    let arretee = (block?.ex ?? []).contains { propose($0, d).state != "ok" }
                    Text(arretee ? String(localized: "Étape \(target.block + 1) arrêtée") : String(localized: "Étape \(target.block + 1) terminée")).sectionLabel()
                        .accessibilityIdentifier("etape-finie")
                    Text("Comment c'était ?").font(.largeTitle.weight(.heavy))
                    Text(block?.kind == .cardio ? L("Pense à ton souffle sur l'ensemble du vélo.") : L("Pense à la dernière série, la plus dure."))
                        .font(.subheadline).foregroundStyle(T.sub)
                    if let b = block, Store.tooFast(d.times, block: target.block, b: b, fmt: fmt) {
                        Label("Étape validée trop vite : elle est enregistrée, mais sans XP.", systemImage: "hourglass")
                            .font(.footnote.weight(.semibold)).foregroundStyle(T.accent)
                            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 12).fill(T.accentSoft))
                    }
                    // Muscles travaillés pendant cette étape
                    let exs = (block?.ex ?? []).map { store.actual($0, d) }
                    let mm = Anatomy.muscles(exs)
                    if !mm.primary.isEmpty || Anatomy.cardio(exs) {
                        MusclesRow(title: L("Muscles travaillés"), primary: mm.primary, support: mm.support, cardio: Anatomy.cardio(exs))
                    }
                    ForEach(block?.ex ?? [], id: \.self) { x in
                        let real = store.actual(x, d)
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: P.icon(real)).foregroundStyle(T.accent)
                                Text(P.name(real)).font(.headline)
                                Spacer()
                                if block?.kind != .cardio {
                                    Text("\(nf(d.kg[x + "|" + fmt] ?? store.startKg(real, fmt) ?? 0)) kg").font(.subheadline.monospacedDigit()).foregroundStyle(T.sub)
                                }
                            }
                            let prevu = propose(x, d).state
                            let etat = states[x] ?? prevu
                            Picker("Résultat", selection: Binding(get: { etat }, set: { states[x] = $0 })) {
                                Text("Tout réussi").tag("ok")
                                Text("En partie").tag("part")
                                if prevu == "skip" { Text("Non fait").tag("skip") }
                            }
                            .pickerStyle(.segmented)
                            .accessibilityIdentifier("resultat-etape-\(x)")
                            if etat != "skip" { FeelChooser(feel: Binding(get: { feels[x] }, set: { feels[x] = $0 }), hints: block?.kind == .cardio ? T.cardioHints : T.feelHints) }
                            if let b = block, b.kind == .cardio, etat != "skip" {
                                CardioFields(data: $cardio, fractionne: b.fractionne, last: store.last(real, fmt)?.entry, foldable: true,
                                             arrete: etat == "part" ? Int(P.minutes(b)) : nil)
                                    .onAppear { if cardio.mins == nil { cardio.mins = propose(x, d).mins } }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(T.bg)
            .safeAreaInset(edge: .bottom) {
                Button("Continuer") { save(fmt: fmt) }
                    .buttonStyle(PrimaryButton())
                    .padding(.horizontal, 16).padding(.bottom, 8)
                    .accessibilityIdentifier("continuer-ressenti")
            }
        }
    }

    private func save(fmt: String) {
        var dd = store.draft(target.day, target.week)
        var results: [String] = []
        for x in block?.ex ?? [] {
            let k = x + "|" + fmt
            let p = propose(x, dd)
            let s = states[x] ?? p.state
            let old = dd.res[k]
            dd.res[k] = ExRes(state: s, last: s == "part" ? (p.last ?? old?.last ?? [7, 6]) : nil, why: nil, feel: s == "skip" ? nil : feels[x])
            if block?.kind == .cardio && s != "skip" {
                // « Tout réussi » : la durée prévue
                var c = cardio
                if s == "ok" { c.mins = nil }
                c.copyCardio(to: &dd.res[k]!)
            }
            results.append(s)
        }
        var xp = 0
        let fast = block.map { Store.tooFast(dd.times, block: target.block, b: $0, fmt: fmt) } ?? true
        if !dd.rewarded.contains(target.block) && dd.rewarded.count < Rewards.maxPaidSteps && !fast && !store.xpCapped() {
            dd.rewarded.append(target.block)
            xp = Rewards.stepXP(results)
        }
        store.setDraft(dd, target.day, target.week)
        onDone(xp)
    }
}
