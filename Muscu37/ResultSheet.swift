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
    @State private var tempoReset = false
    /// Vélo coché sans le coach : durée (prévue par défaut), calories, résistance, distance
    @State private var cardio = ExRes(state: "ok")
    /// Réponses à l'ouverture (nil : pas encore lues) ; différentes, on demande avant de fermer
    @State private var depart: [ExRes]?
    private var choix: [ExRes] { [ExRes(state: state, last: last, why: why, feel: feel), cardio] }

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
                    enTete(real, d)
                    resultat
                    if state == "part" && !isCardio { partial }
                    if state != "skip", let b = block, isCardio {
                        CardioFields(data: $cardio, fractionne: b.fractionne, last: store.last(real, fmt)?.entry, planned: plannedMinutes, foldable: state != "part")
                    }
                    if state != "skip" { feelPicker(real: real) }
                    if state != "ok" { reasons }
                    if real != target.ex {
                        Button("Revenir à \(P.name(target.ex))") {
                            var dd = store.draft(target.day, target.week)
                            dd.swap[target.ex] = nil
                            store.setDraft(dd, target.day, target.week)
                        }
                        .font(.callout.weight(.semibold)).foregroundStyle(T.sub).frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(T.bg)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 10) {
                    Button("Remplacer par un autre exercice") { pickSwap = true }.multilineTextAlignment(.center).buttonStyle(SecondaryButton())
                    Button("Enregistrer") { save() }.buttonStyle(PrimaryButton()).accessibilityIdentifier("enregistrer-resultat")
                }
                .padding(.horizontal, 20).padding(.vertical, 12).background(T.bg)
            }
            .navigationTitle(P.name(real, fmt: fmt))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if d.res[key] != nil {
                    ToolbarItem(placement: .destructiveAction) {
                        Button("Effacer") {
                            // Étape décochée : elle ne compte plus, ni dans les progrès ni en XP
                            store.clearResult(day: target.day, week: target.week, block: target.block, ex: target.ex, key: key)
                            dismiss()
                        }
                        .tint(T.ink)
                    }
                }
            }
            .formulaire(modifie: depart.map { $0 != choix } ?? false, annuler: true)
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
                guard depart == nil else { return }
                let r = d.res[key]
                state = r?.state ?? "ok"
                feel = r?.feel
                why = r?.why
                last = r?.last ?? defaultLast()
                if let r { cardio = r }
                depart = choix
            }
        }
    }

    private func defaultLast() -> [Int] {
        guard let b = block else { return [7, 7] }
        if b.kind == .k37 { return [7, 6] }
        return [b.kind == .heavy ? 3 : max(b.sets - 1, 0)]
    }

    /// Étape, format et charge ; séries automatiques : le tempo appris, et de quoi le remettre à zéro
    private func enTete(_ real: String, _ d: Draft) -> some View {
        VStack(spacing: 2) {
            Text(isCardio ? "Étape \(target.block + 1) · \(P.subtitle(block!, fmt: fmt))"
                 : "Étape \(target.block + 1) · \(P.fmtLabel(fmt)) · \(nf(d.kg[key] ?? store.startKg(real, fmt) ?? 0)) kg")
            if fmt == "37" && Tempo.connu(real) {
                HStack(spacing: 4) {
                    Text("Tempo appris : \(nf(Tempo.secondes(real, ajuste: 0))) s/rép. ·")
                    Button { tempoReset = true } label: { Text("Réinitialiser").fontWeight(.semibold).foregroundStyle(T.ink).contentShape(Rectangle().inset(by: -10)) }
                        .accessibilityIdentifier("resultat-tempo")
                }
            }
        }
        .font(.subheadline).foregroundStyle(T.sub).multilineTextAlignment(.center).frame(maxWidth: .infinity)
    }

    /// Tout fait, en partie, non fait ; ce que ça veut dire, dessous
    private var resultat: some View {
        let sens: String? = state == "skip" ? L("L'étape reste enregistrable, la charge ne change pas")
            : state == "part" ? (isCardio ? L("Arrêté avant la fin : note tes minutes") : nil)
            : isCardio ? L("Jusqu'au bout") : fmt == "37" ? L("3-4-5-6-7 sur les 2 cycles") : L("Toutes les séries prévues")
        return VStack(spacing: 8) {
            HStack(spacing: 0) {
                option("ok", isCardio ? L("Fait") : L("Tout fait"))
                option("part", L("En partie"))
                option("skip", L("Non fait"))
            }
            .padding(3).background(Capsule().fill(Color(hex: 0xE4E4E0)))
            if let sens { Text(sens).font(.footnote).foregroundStyle(T.sub).multilineTextAlignment(.center) }
        }
    }

    private func option(_ s: String, _ t: String) -> some View {
        Button { Haptics.tap(); withAnimation(.snappy) { state = s } } label: {
            Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 6).frame(maxWidth: .infinity, minHeight: 38).background { if state == s { Capsule().fill(T.card) } }.contentShape(Rectangle())
        }
        .buttonStyle(Nu())
        .accessibilityAddTraits(state == s ? .isSelected : [])
        .accessibilityIdentifier("option-\(s)")
    }

    @ViewBuilder
    private var partial: some View {
        if let b = block, b.kind == .k37 {
            VStack(spacing: 0) {
                cycle(0)
                Divider()
                cycle(1)
            }
            .padding(.horizontal, 18).card()
        } else if let b = block {
            let n = b.kind == .heavy ? 4 : b.sets, faites = min(last.first ?? 0, n)
            pas(L("Séries faites, sur") + " \(n)", "Séries réussies", Binding(get: { faites }, set: { last = [$0] }), 0...n, "\(faites)", "resultat-series")
                .padding(.horizontal, 18).card()
        }
    }

    /// Dernière série réussie d'un cycle 3-4-5-6-7 ; 2 (affiché « – ») : aucune
    private func cycle(_ c: Int) -> some View {
        let n = c < last.count ? last[c] : 2
        return pas(String(localized: "Dernière série, cycle \(c + 1)"), "Dernière série réussie, par cycle", Binding(get: { n }, set: { v in
            let autre = last.count > 1 ? last[1] : 2, x = c == 0 ? [v, autre] : [last.first ?? 7, v]
            // 2e cycle pas commencé : noté comme le fait le coach, sans lui
            last = x[1] > 2 ? x : [x[0]]
        }), 2...7, n > 2 ? "\(n)" : "–", "resultat-cycle-\(c + 1)")
    }

    private func pas(_ nom: String, _ voix: LocalizedStringKey, _ v: Binding<Int>, _ bornes: ClosedRange<Int>, _ texte: String, _ id: String) -> some View {
        HStack {
            Text(nom).font(.body.weight(.medium)).foregroundStyle(T.ink).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Pas(nom: voix, valeur: v, bornes: bornes, cran: 1, texte: texte, id: id)
        }
        .frame(minHeight: 62)
    }

    private var reasons: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Pourquoi ? Facultatif").sectionLabel().padding(.horizontal, 4)
            FlowRow(items: ["Douleur", "Manque de temps", "Machine prise", "Autre"]) { r in
                Button { Haptics.tap(); why = (why == r ? nil : r) } label: {
                    Text(L(r)).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
                        .padding(.horizontal, 17).frame(minHeight: 44)
                        .background(Capsule().fill(why == r ? T.ink : T.card))
                        .foregroundStyle(why == r ? .white : T.ink)
                }
                .buttonStyle(Nu()).accessibilityAddTraits(why == r ? .isSelected : [])
            }
        }
    }

    private func feelPicker(real: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Comment c'était ?").sectionLabel().padding(.horizontal, 4).padding(.top, 4)
            FeelChooser(feel: $feel, hints: isCardio ? T.cardioHints : T.feelHints).padding(14).card()
            if let f = feel, !isCardio {
                AdvicePreview(ex: real, fmt: fmt, kg: store.draft(target.day, target.week).kg[key] ?? store.startKg(real, fmt) ?? 0,
                              result: state, feel: f)
            }
        }
    }

    private func save() {
        var dd = store.draft(target.day, target.week)
        if dd.started == nil { dd.started = Date() }
        dd.res[key] = ExRes(state: state, last: state == "part" && !isCardio ? last : nil, why: state == "ok" ? nil : why,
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

/// Les 5 niveaux de ressenti, et ce que veut dire le choix
struct FeelChooser: View {
    @Binding var feel: Int?
    var hints = T.feelHints
    var body: some View {
        VStack(spacing: 8) {
            FeelChips(feel: $feel, hints: hints)
            if let feel { Text(hints[feel]).font(.footnote).foregroundStyle(T.sub).multilineTextAlignment(.center) }
        }
        .frame(maxWidth: .infinity)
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
        .frame(maxWidth: .infinity, alignment: .leading).padding(12).card()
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
