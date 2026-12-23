import SwiftUI

struct ResultTarget: Identifiable {
    var id: String { day + week + "\(block)" + ex }
    var day: String
    var week: String
    var block: Int
    var ex: String
}

/// Résultat d'un exercice : réussi, en partie (où on s'est arrêté), pas fait (raison), ressenti, remplacement.
struct ResultSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(UIState.self) private var ui
    let target: ResultTarget
    @State private var state = "ok"
    @State private var last: [Int] = []
    @State private var why: String?
    @State private var feel: Int?
    @State private var pickSwap = false
    @State private var loaded = false
    @State private var tempoReset = false
    /// Vélo coché sans le coach : durée (prévue par défaut), calories, résistance, distance
    @State private var cardio = ExRes(state: "ok")

    private var day: Day { P.day(target.day) }
    private var block: Block? {
        let b = day.blocks(target.week)
        return target.block < b.count ? b[target.block] : nil
    }
    private var fmt: String { block.map { P.fmt($0, upper: day.upper, week: target.week) } ?? "37" }
    private var key: String { target.ex + "|" + fmt }
    private var isCardio: Bool { block?.kind == .cardio }
    /// Minutes prévues (moitié si fait en partie) : comptées si on laisse la durée vide
    private var plannedMinutes: Int { block.map { Int(P.minutes($0)) / (state == "part" ? 2 : 1) } ?? 20 }

    var body: some View {
        let d = store.draft(target.day, target.week)
        let real = store.actual(target.ex, d)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(P.name(real)).font(.title2.weight(.heavy))
                        Text(isCardio ? "Étape \(target.block + 1) · \(P.subtitle(block!, fmt: fmt))"
                             : "Étape \(target.block + 1) · \(P.fmtLabel(fmt)) · \(nf(d.kg[key] ?? store.startKg(real, fmt) ?? 0)) kg")
                            .font(.subheadline).foregroundStyle(T.sub)
                        // Séries automatiques : le tempo appris de l'exercice, et de quoi le remettre à zéro
                        if fmt == "37" && Tempo.connu(real) {
                            HStack(spacing: 4) {
                                Text("Tempo appris : \(nf(Tempo.secondes(real, ajuste: 0))) s/rép. ·").foregroundStyle(T.sub)
                                Button("Réinitialiser") { tempoReset = true }.fontWeight(.semibold).foregroundStyle(T.accent)
                                    .accessibilityIdentifier("resultat-tempo")
                            }
                            .font(.subheadline).padding(.top, 4)
                        }
                    }
                    option("ok", isCardio ? L("Fait") : L("Toutes les séries réussies"), isCardio ? L("Jusqu'au bout") : fmt == "37" ? L("3-4-5-6-7 sur les 2 cycles") : L("Toutes les séries prévues"))
                    option("part", L("En partie"), isCardio ? L("Arrêté avant la fin : note tes minutes") : L("Tu indiques où tu t'es arrêté"))
                    option("skip", L("Non fait"), L("L'étape reste enregistrable, la charge ne change pas"))

                    if state == "part" && !isCardio { partial }
                    if state == "skip" { reasons }
                    if state != "skip", let b = block, isCardio {
                        CardioFields(data: $cardio, fractionne: b.fractionne, last: store.last(real, fmt)?.entry, planned: plannedMinutes, foldable: state != "part")
                    }
                    if state != "skip" { feelPicker(real: real) }

                    Button { pickSwap = true } label: {
                        Label("Remplacer par un autre exercice", systemImage: "arrow.left.arrow.right")
                            .font(.subheadline.bold()).frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .foregroundStyle(T.accent)
                    if real != target.ex {
                        Button("Revenir à \(P.name(target.ex))") {
                            var dd = store.draft(target.day, target.week)
                            dd.swap[target.ex] = nil
                            store.setDraft(dd, target.day, target.week)
                        }
                        .font(.subheadline).frame(maxWidth: .infinity)
                    }
                }
                .padding(16)
            }
            .background(T.bg)
            .safeAreaInset(edge: .bottom) {
                Button("Enregistrer") { save() }
                    .buttonStyle(PrimaryButton())
                    .padding(.horizontal, 16).padding(.bottom, 8)
                    .accessibilityIdentifier("enregistrer-resultat")
            }
            .navigationTitle("Résultat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } }
                if d.res[key] != nil {
                    ToolbarItem(placement: .destructiveAction) {
                        Button("Effacer") {
                            // Étape décochée : elle ne compte plus, ni dans les progrès ni en XP
                            store.clearResult(day: target.day, week: target.week, block: target.block, ex: target.ex, key: key)
                            dismiss()
                        }
                    }
                }
            }
            .alert(String(localized: "Réinitialiser le tempo de \(P.name(real)) ?"), isPresented: $tempoReset) {
                Button("Réinitialiser", role: .destructive) { Tempo.reinitialiser(real) }
                Button("Annuler", role: .cancel) {}
            } message: {
                Text(String(localized: "Il repart de \(nf(Tempo.depart(real))) s par répétition. Les autres exercices ne changent pas."))
            }
            .sheet(isPresented: $pickSwap) {
                ExerciseLibrary(title: L("Remplacer pour cette séance")) { x in
                    var dd = store.draft(target.day, target.week)
                    dd.swap[target.ex] = x == target.ex ? nil : x
                    store.setDraft(dd, target.day, target.week)
                }
                .environment(store)
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                let r = d.res[key]
                state = r?.state ?? "ok"
                feel = r?.feel
                why = r?.why
                last = r?.last ?? defaultLast()
                if let r { cardio = r }
            }
        }
    }

    private func defaultLast() -> [Int] {
        guard let b = block else { return [7, 7] }
        if b.kind == .k37 { return [7, 6] }
        return [b.kind == .heavy ? 3 : max(b.sets - 1, 0)]
    }

    private func option(_ s: String, _ t: String, _ sub: String) -> some View {
        Button { withAnimation(.snappy) { state = s } } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle().strokeBorder(state == s ? T.accent : Color(hex: 0xCFCFCA), lineWidth: 2)
                    if state == s { Circle().fill(T.accent).padding(6) }
                }
                .frame(width: 24, height: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t).font(.headline).foregroundStyle(T.ink)
                    Text(sub).font(.caption).foregroundStyle(T.sub)
                }
                Spacer()
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14).fill(T.card))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(state == s ? T.accent : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("option-\(s)")
    }

    @ViewBuilder
    private var partial: some View {
        if let b = block, b.kind == .k37 {
            Text("Dernière série réussie, par cycle").font(.subheadline.bold()).padding(.top, 4)
            ForEach(0..<2, id: \.self) { c in
                HStack(spacing: 8) {
                    Text("Cycle \(c + 1)").font(.subheadline).foregroundStyle(T.sub).frame(width: 64, alignment: .leading)
                    ForEach([3, 4, 5, 6, 7], id: \.self) { n in
                        let on = c < last.count && n <= last[c]
                        Button {
                            while last.count < 2 { last.append(7) }
                            last[c] = (last[c] == n) ? n - 1 : n
                        } label: {
                            Text("\(n)").font(T.display(20))
                                .frame(width: 44, height: 40)
                                .background(RoundedRectangle(cornerRadius: 10).fill(on ? T.ink : Color(hex: 0xE4E4E0)))
                                .foregroundStyle(on ? .white : T.sub)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        } else if let b = block {
            let n = b.kind == .heavy ? 4 : b.sets
            Stepper("Séries réussies : \(last.first ?? 0) sur \(n)", value: Binding(
                get: { last.first ?? 0 }, set: { last = [min(max($0, 0), n)] }), in: 0...n)
                .padding(14).card()
        }
    }

    private var reasons: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Pourquoi ? (facultatif)").font(.subheadline.bold())
            FlowRow(items: ["Machine prise", "Douleur", "Manque de temps", "Autre"]) { r in
                Button { why = (why == r ? nil : r) } label: {
                    Text(L(r)).font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14).frame(height: 38)
                        .background(Capsule().fill(why == r ? T.ink : Color(hex: 0xE4E4E0)))
                        .foregroundStyle(why == r ? .white : T.ink)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func feelPicker(real: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Comment c'était ?").font(.subheadline.bold()).padding(.top, 4)
            FeelChooser(feel: $feel, hints: isCardio ? T.cardioHints : T.feelHints)
            if let f = feel, !isCardio {
                AdvicePreview(ex: real, fmt: fmt, kg: store.draft(target.day, target.week).kg[key] ?? store.startKg(real, fmt) ?? 0,
                              result: state, feel: f)
            }
        }
    }

    private func save() {
        var dd = store.draft(target.day, target.week)
        if dd.started == nil { dd.started = Date() }
        dd.res[key] = ExRes(state: state, last: state == "part" && !isCardio ? last : nil, why: state == "skip" ? why : nil,
                            feel: state == "skip" ? nil : feel)
        if isCardio && state != "skip" {
            var c = cardio
            c.mins = c.mins ?? plannedMinutes
            c.copyCardio(to: &dd.res[key]!)
        }
        // Étape gardée en partie, puis notée réussie à la main : elle n'est plus à reprendre
        if let b = block, b.ex.allSatisfy({ dd.res[$0 + "|" + fmt]?.state == "ok" }) { dd.gardees.removeAll { $0 == target.block } }
        store.setDraft(dd, target.day, target.week)
        Haptics.tap()
        dismiss()
        // Retour visuel une fois la feuille fermée : exercice validé, ou étape terminée
        let name = P.name(store.actual(target.ex, dd)), st = state, i = target.block, f = fmt
        let blk = block, u = ui, sto = store, snap = dd
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            guard let b = blk, sto.stepDone(b, fmt: f, snap) else { u.celebrate(.exercise(name, state: st)); return }
            let started = snap.times.contains { $0.b == i && !$0.warm }
            let fast = Store.tooFast(snap.times, block: i, b: b, fmt: f)
            let results = b.ex.map { snap.res[$0 + "|" + f]?.state ?? "ok" }
            let xp = fast || sto.xpCapped() ? 0 : Rewards.stepXP(results)
            let why = sto.xpCapped() ? L("déjà 2 séances récompensées en 24 h") : (started ? L("étape faite trop vite") : L("étape cochée sans le coach"))
            u.celebrate(.step(i, xp: xp, reason: xp > 0 ? nil : why, records: sto.newRecords(b, fmt: f, snap)))
        }
    }
}

/// Les 5 niveaux de ressenti
struct FeelChooser: View {
    @Binding var feel: Int?
    var hints = T.feelHints
    var body: some View {
        VStack(spacing: 6) {
            ForEach(0..<5, id: \.self) { i in
                Button { feel = i } label: {
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 5).fill(T.feelColors[i]).frame(width: 10, height: 28)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(T.feelLabels[i]).font(.subheadline.bold()).foregroundStyle(T.ink)
                            Text(hints[i]).font(.caption).foregroundStyle(T.sub)
                        }
                        Spacer()
                        if feel == i { Image(systemName: "checkmark").font(.subheadline.bold()).foregroundStyle(T.accent) }
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 12).fill(T.card))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(feel == i ? T.accent : .clear, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("ressenti-\(i)")
            }
        }
    }
}

/// Ce que le ressenti changera pour la prochaine séance
struct AdvicePreview: View {
    @Environment(Store.self) private var store
    let ex: String
    let fmt: String
    let kg: Double
    let result: String
    let feel: Int
    var body: some View {
        var h = store.history(ex, fmt)
        h.append((date: Store.today(), e: Entry(ex: ex, fmt: fmt, kg: kg, ok: result == "ok", res: result, feel: feel)))
        let a = Store.advise(ex: ex, fmt: fmt, history: h)
        let (icon, title, color): (String, String, Color) = {
            guard let a else { return ("equal", String(localized: "On garde \(nf(kg)) kg la prochaine fois"), T.sub) }
            return a.to > a.from ? ("arrow.up", String(localized: "Prochaine fois : \(nf(a.to)) kg proposé"), T.ok) : ("arrow.down", String(localized: "Prochaine fois : \(nf(a.to)) kg proposé"), T.accent)
        }()
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.headline).foregroundStyle(color)
                .frame(width: 36, height: 36).background(Circle().fill(color.opacity(0.12)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold())
                Text(a?.reason ?? L("La charge reste la même tant que ce n'est pas facile plusieurs fois de suite."))
                    .font(.caption).foregroundStyle(T.sub)
            }
        }
        .padding(12).card()
    }
}

/// Mise en page qui passe à la ligne (raisons, filtres)
struct FlowRow<Item: Hashable, Content: View>: View {
    let items: [Item]
    let content: (Item) -> Content
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { ForEach(items, id: \.self) { content($0) } }
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) { ForEach(items.prefix((items.count + 1) / 2).map { $0 }, id: \.self) { content($0) } }
                HStack(spacing: 8) { ForEach(items.dropFirst((items.count + 1) / 2).map { $0 }, id: \.self) { content($0) } }
            }
        }
    }
}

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
        if b.kind == .cardio {
            // Vélo arrêté avant la fin : les minutes pédalées
            let m = Store.minutesVelo(d.times, block: target.block)
            if m >= Int(P.minutes(b)) { return ExRes(state: "ok") }
            var r = ExRes(state: m > 0 ? "part" : "skip")
            r.mins = m > 0 ? m : nil
            return r
        }
        return Store.partial(d.times, block: target.block, ex: store.actual(x, d), b: b) ?? ExRes(state: "skip")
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

// MARK: Charges à revoir

struct AdviceSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let dayId: String
    let week: String
    @State private var decided: [String: Bool] = [:]

    var body: some View {
        let day = P.day(dayId)
        let advices = store.advices(day: day, week: week)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("\(day.titleL) · avant de commencer").sectionLabel()
                    Text("\(advices.count) charge\(advices.count > 1 ? "s" : "") à revoir").font(.title.weight(.heavy))
                    Text("Rien ne change sans ton accord.").font(.subheadline).foregroundStyle(T.sub)
                    ForEach(advices) { a in card(a) }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Comment l'app décide").sectionLabel()
                        Text("Monter : tout réussi et « facile » 3 séances de suite, au moins 2 semaines à cette charge, ou « trop facile » une fois.\nBaisser : « très difficile » ou séries ratées 2 fois de suite.\nSinon, on garde : le corps continue de s'adapter.")
                            .font(.footnote).foregroundStyle(T.sub)
                    }
                    .padding(.top, 6)
                }
                .padding(16)
            }
            .background(T.bg)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Terminé") {
                        var d = store.draft(dayId, week)
                        d.advised = true
                        store.setDraft(d, dayId, week)
                        dismiss()
                    }
                }
            }
        }
    }

    private func card(_ a: Advice) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: P.icon(a.ex)).foregroundStyle(T.accent)
                Text(P.name(a.ex)).font(.headline)
                Spacer()
                Text("\(nf(a.from)) → \(nf(a.to)) kg").font(T.display(22)).foregroundStyle(a.to > a.from ? T.ok : T.accent)
            }
            Text(a.reason).font(.subheadline).foregroundStyle(T.sub)
            HStack(spacing: 6) {
                ForEach(Array(a.feels.enumerated()), id: \.offset) { _, f in
                    if let f {
                        Text(T.feelLabels[f]).font(.caption2.weight(.bold))
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill(T.feelColors[f].opacity(0.15)))
                            .foregroundStyle(T.feelColors[f])
                    }
                }
            }
            if let d = decided[a.key] {
                Text(d ? L("Charge changée pour aujourd'hui") : L("Charge gardée")).font(.subheadline.bold()).foregroundStyle(T.ok)
            } else {
                HStack(spacing: 8) {
                    Button("Garder \(nf(a.from))") { decided[a.key] = false }
                        .buttonStyle(SecondaryButton())
                    Button("Passer à \(nf(a.to))") {
                        var d = store.draft(dayId, week)
                        d.kg[a.key] = a.to
                        store.setDraft(d, dayId, week)
                        decided[a.key] = true
                    }
                    .buttonStyle(PrimaryButton())
                }
            }
        }
        .padding(16).card()
    }
}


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

// MARK: Données du vélo

/// Valeurs facultatives du vélo, communes au résultat noté (ExRes) et à la séance enregistrée (Entry)
protocol CardioData {
    var kcal: Int? { get set }
    var resist: [Int]? { get set }
    var mins: Int? { get set }
    var km: Double? { get set }
}
extension Entry: CardioData {}
extension ExRes: CardioData {}

extension CardioData {
    /// Copie bornée (mêmes limites qu'à l'import) ; les calories ou la distance demandent l'accès à Santé s'il manque
    @MainActor func copyCardio<T: CardioData>(to t: inout T) {
        t.kcal = kcal.flatMap { (1...5000).contains($0) ? $0 : nil }
        t.resist = resist.flatMap { r in r.allSatisfy { $0 == 0 } ? nil : r.map { min(max($0, 0), 100) } }
        t.mins = mins.flatMap { (1...300).contains($0) ? $0 : nil }
        t.km = km.flatMap { $0 > 0 && $0 <= 500 ? $0 : nil }
        if (t.kcal != nil || t.km != nil) && Sante.enabled { Task { _ = await Sante.shared.requestAccess() } }
    }
}

/// Champs du vélo au style des cases de charge : la dernière valeur en gris ; durée seulement si on la demande
struct CardioFields<D: CardioData>: View {
    @Binding var data: D
    let fractionne: Bool
    let last: Entry?
    /// Minutes prévues, proposées quand le vélo est noté sans le coach (nil : pas de durée à saisir)
    var planned: Int? = nil
    /// Fin d'étape : repliés derrière une ligne, pour ne pas faire un questionnaire
    var foldable = false
    /// Vélo arrêté avant la fin : la durée reste visible, sur ce nombre de minutes prévues
    var arrete: Int? = nil
    @State private var open = false

    var body: some View {
        if foldable && !open {
            if let p = arrete { duree(p).padding(.horizontal, 14).card() }
            Button { withAnimation(.snappy) { open = true } } label: {
                Label("Ajouter mes chiffres (facultatif)", systemImage: "plus.circle")
                    .font(.subheadline.bold()).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .foregroundStyle(T.accent)
            .accessibilityIdentifier("ajouter-chiffres")
        } else { fields }
    }

    private func duree(_ p: Int) -> some View {
        field(L("Durée"), $data.mins, p, unit: String(localized: "min sur \(p)"), id: "minutes", format: IntegerFormatStyle<Int>())
    }

    private var fields: some View {
        VStack(spacing: 0) {
            if let p = arrete { duree(p) }
            if let p = planned { field(L("Durée"), $data.mins, p, unit: "min", id: "minutes", format: IntegerFormatStyle<Int>()) }
            field(L("Calories"), $data.kcal, last?.kcal, unit: "kcal", id: "kcal", format: IntegerFormatStyle<Int>())
            field(fractionne ? L("Résistance minutes fortes") : L("Résistance"), resist(0), last?.resist?.first, unit: L("niv."), id: "resistance", format: IntegerFormatStyle<Int>())
            if fractionne { field(L("Résistance minutes faciles"), resist(1), last?.resist?.dropFirst().first, unit: L("niv."), id: "resistance-facile", format: IntegerFormatStyle<Int>()) }
            field(L("Distance"), $data.km, last?.km, unit: "km", id: "km", format: FloatingPointFormatStyle<Double>().precision(.fractionLength(0...1)), pad: .decimalPad)
            Text(planned == nil ? L("Facultatif · en gris, la dernière fois") : L("Durée : celle prévue si tu la laisses vide · le reste est facultatif"))
                .font(.caption).foregroundStyle(T.sub)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
        }
        .padding(.horizontal, 14).card()
    }

    /// Résistance forte (0) ou facile (1), rangée dans un seul tableau
    private func resist(_ i: Int) -> Binding<Int?> {
        Binding(get: { data.resist.flatMap { i < $0.count && $0[i] > 0 ? $0[i] : nil } },
                set: { v in var r = data.resist ?? []; while r.count <= i { r.append(0) }; r[i] = v ?? 0; data.resist = r })
    }

    private func field<F: ParseableFormatStyle>(_ title: String, _ v: Binding<F.FormatInput?>, _ last: F.FormatInput?, unit: String, id: String,
                                                format: F, pad: UIKeyboardType = .numberPad) -> some View where F.FormatOutput == String {
        HStack {
            Text(title).font(.subheadline)
            Spacer()
            TextField(last.map { format.format($0) } ?? "–", value: v, format: format)
                .keyboardType(pad).multilineTextAlignment(.trailing)
                .font(.body.monospacedDigit().weight(.semibold))
                .frame(width: 58)
                .padding(.vertical, 6).padding(.horizontal, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(T.bg))
                .accessibilityLabel(Text(title))
                .accessibilityIdentifier(id)
            Text(unit).font(.caption).foregroundStyle(T.sub).fixedSize().frame(minWidth: 30, alignment: .leading)
        }
        .padding(.vertical, 8)
    }
}
