import Foundation

/// Séance : rattrapage, records, durées et construction du journal (sorti de Store.swift en 2.10, sans changement de logique)
extension Store {
    // MARK: Rattrapage (séance restée ouverte)

    /// Séance restée ouverte sans action depuis au moins 30 min, pas encore rattrapée, avec des étapes non notées
    func catchUp(_ now: Date = Date()) -> (day: String, week: String, away: TimeInterval, blocks: [Int])? {
        guard let o = openSession(), o.draft.declaredAt == nil, let last = o.draft.lastActivity else { return nil }
        let away = now.timeIntervalSince(last)
        guard away >= 30 * 60, away < Store.openWindow else { return nil }
        let d = P.day(o.day)
        let left = d.blocks(o.week).enumerated().filter { !stepDone($0.element, fmt: P.fmt($0.element, upper: d.upper, week: o.week), o.draft) }.map(\.offset)
        return left.isEmpty ? nil : (o.day, o.week, away, left)
    }

    /// Déjà 2 séances récompensées dans les dernières 24 h : la suivante ne rapporte pas d'XP d'étape
    func xpCapped(_ now: Date = Date()) -> Bool {
        data.logs.filter { now.timeIntervalSince($0.start ?? D.date($0.date)) < 24 * 3600 && $0.entries.contains { $0.fast != true && $0.result != "skip" } }
            .count >= Rewards.maxPaidPer24h
    }

    /// Les étapes cochées tiennent-elles dans le temps d'absence ? (au moins la moitié de leur durée prévue)
    static func declarable(planned: [Double], away: TimeInterval) -> Bool { planned.reduce(0, +) * 0.5 <= away }

    /// Note les étapes faites hors de l'appli (une seule fois par séance)
    func declare(day: String, week: String, blocks: [Int], kg: [String: Double], confirmed: Bool, now: Date = Date()) {
        var d = draft(day, week)
        guard d.declaredAt == nil else { return }
        let dd = P.day(day), all = dd.blocks(week)
        for i in blocks where i < all.count {
            let b = all[i], f = P.fmt(b, upper: dd.upper, week: week)
            for x in b.ex {
                let k = x + "|" + f
                d.res[k] = ExRes(state: "ok")
                if let v = kg[k] { d.kg[k] = v }
            }
        }
        d.declared = blocks.sorted()
        d.declaredAt = now
        d.confirmed = confirmed
        setDraft(d, day, week)
    }

    /// Décocher un exercice : on efface son résultat ET les séries que le coach avait notées,
    /// sinon la séance les reprenait à l'enregistrement (et l'XP restait)
    func clearResult(day: String, week: String, block: Int, ex: String, key: String) {
        var d = draft(day, week)
        let real = actual(ex, d)
        d.res[key] = nil
        d.times.removeAll { $0.b == block && $0.x == real && !$0.warm }
        d.rewarded.removeAll { $0 == block }
        setDraft(d, day, week)
    }

    /// Exercices au poids du corps : pas de charge à demander
    static let bodyweight: Set<String> = ["releves", "relevesPointes"]

    /// Exercices de l'étape sans charge connue (ni notée, ni précédente, ni de départ) : clés « exercice|format »
    func missingKg(day: Day, week: String, block i: Int) -> [String] {
        let blocks = day.blocks(week)
        guard i < blocks.count else { return [] }
        let b = blocks[i], f = P.fmt(b, upper: day.upper, week: week), d = draft(day.id, week)
        return b.ex.filter { x in
            let real = actual(x, d)
            return !Store.bodyweight.contains(real) && !P.cardioEx.contains(real) && d.kg[x + "|" + f] == nil && startKg(real, f) == nil
        }.map { $0 + "|" + f }
    }

    /// Exercice réellement fait (prévu ou remplaçant)
    func actual(_ x: String, _ d: Draft) -> String { d.swap[x] ?? x }

    /// Records battus dans une étape (même règle que Rewards : charge réussie plus lourde que toutes les précédentes) : « Nom · 22,5 kg »
    func newRecords(_ b: Block, fmt: String, _ d: Draft) -> [String] {
        var out: [String] = []
        if b.kind == .cardio { return newBikeRecords(b, fmt: fmt, d) }
        for x in b.ex {
            let k = x + "|" + fmt
            guard (d.res[k]?.state ?? "ok") == "ok", let kg = d.kg[k] else { continue }
            let real = actual(x, d)
            var best: Double? = nil
            for l in data.logs {
                for e in l.entries where e.ex == real && e.fmt == fmt && e.result == "ok" && e.fast != true && e.decl != true {
                    best = max(best ?? 0, e.recordKg)
                }
            }
            if let best, kg > best { out.append(P.name(real) + " · " + nf(kg) + " kg") }
        }
        return out
    }

    /// Vélo : calories ou distance au-dessus de tous les vélos précédents de même type et même durée prévue (« Vélo · 312 kcal »)
    private func newBikeRecords(_ b: Block, fmt: String, _ d: Draft) -> [String] {
        var out: [String] = []
        for x in b.ex {
            guard let r = d.res[x + "|" + fmt], r.state == "ok" else { continue }
            let key = x + "|" + fmt + "|" + String(Int(P.minutes(b)))
            for (m, v) in Rewards.bikeMetrics(r) {
                guard let v else { continue }
                var best: Double? = nil
                for l in data.logs {
                    for e in l.entries where e.result == "ok" && e.fast != true && e.decl != true && Rewards.bikeKey(e, in: l) == key {
                        if let p = Rewards.bikeMetrics(e).first(where: { $0.0 == m })?.1 { best = max(best ?? 0, p) }
                    }
                }
                if let best, v > best { out.append(P.name(x) + " · " + (m == "kcal" ? "\(Int(v)) kcal" : nf(v) + " km")) }
            }
        }
        return out
    }

    func stepDone(_ b: Block, fmt: String, _ d: Draft) -> Bool {
        !b.ex.isEmpty && b.ex.allSatisfy { d.res[$0 + "|" + fmt] != nil }
    }

    var sortedLogs: [LogItem] { data.logs.sorted { $0.id > $1.id } }

    func last(_ ex: String, _ fmt: String) -> (entry: Entry, date: String)? {
        for l in sortedLogs {
            if let e = l.entries.first(where: { $0.ex == ex && $0.fmt == fmt && $0.result != "skip" }) { return (e, l.date) }
        }
        return nil
    }

    /// Charge proposée par défaut : la dernière notée (exercice non sauté), sinon la charge de départ.
    /// Après une longue pause, remonte vers l'ancienne charge par paliers (le ressenti peut accélérer ou freiner).
    func startKg(_ ex: String, _ fmt: String) -> Double? {
        guard let l = last(ex, fmt) else { return P.defaults[ex] }
        let kg = l.entry.kg
        guard let r = data.ramps[ex + "|" + fmt], kg < r.target, l.date >= r.since else { return kg }
        if l.entry.feel == 0 { return r.target }
        if l.entry.feel == 4 || l.entry.result == "part" { return kg }
        return min(r.target, kg + r.inc)
    }

    /// Résultat d'un exercice d'après les séries chronométrées (séance interrompue)
    static func partial(_ marks: [TimeMark], block: Int, ex: String, b: Block) -> ExRes? {
        let done = marks.filter { $0.b == block && $0.w && !$0.warm && $0.x == ex && $0.e != nil }
        guard !done.isEmpty else { return nil }
        if b.kind == .k37 {
            var cycles: [Int] = []
            var prev = 0
            for m in done {
                let n = Int(String(m.l.prefix { $0.isNumber })) ?? 0
                if cycles.isEmpty || n < prev { cycles.append(n) } else { cycles[cycles.count - 1] = n }
                prev = n
            }
            let full = cycles.count >= 2 && cycles.prefix(2).allSatisfy { $0 >= 7 }
            return ExRes(state: full ? "ok" : "part", last: full ? nil : Array(cycles.prefix(2)))
        }
        let n = b.kind == .heavy ? 4 : b.sets
        let sets = P.uni.contains(ex) ? done.count / 2 : done.count
        return sets >= n ? ExRes(state: "ok") : ExRes(state: "part", last: [sets])
    }

    /// Durées par étape à partir des chronos
    static func timing(_ marks: [TimeMark]) -> [BlockTiming] {
        let real = marks.filter { !$0.warm && $0.e != nil }
        return Set(real.map(\.b)).sorted().map { b in
            let m = real.filter { $0.b == b }
            let start = m.map(\.s).min() ?? Date(), end = m.compactMap(\.e).max() ?? start
            func secs(_ t: TimeMark) -> Int { Int(((t.e ?? t.s).timeIntervalSince(t.s)).rounded()) }
            return BlockTiming(step: b, total: Int(end.timeIntervalSince(start).rounded()),
                               work: m.filter(\.w).map(secs), rest: m.filter { !$0.w }.map(secs), end: end)
        }
    }

    /// Construit la séance à enregistrer à partir du brouillon : toutes les étapes, faites ou non,
    /// y compris celles interrompues en cours de route (d'après les séries chronométrées).
    /// Temps prévu d'une étape : repos + environ 25 s par série
    static func plannedSecs(_ b: Block, fmt: String) -> Double {
        let st = P.steps(b, fmt: fmt)
        return st.reduce(0) { $0 + ($1.work ? 25 : Double($1.secs)) }
    }

    /// Étape faite en moins de la moitié de son temps prévu (d'après les chronos), ou cochée sans coach
    static func tooFast(_ times: [TimeMark], block i: Int, b: Block, fmt: String, now: Date = Date()) -> Bool {
        let spent = times.filter { $0.b == i && !$0.warm }.reduce(0.0) { $0 + max(0, ($1.e ?? now).timeIntervalSince($1.s)) }
        return spent < plannedSecs(b, fmt: fmt) * 0.5
    }

    func buildLog(day: Day, week: String, _ d: Draft, date: String = Store.today(), live: Bool = true) -> LogItem {
        var entries: [Entry] = []
        for (i, b) in day.blocks(week, on: date).enumerated() {
            let f = P.fmt(b, upper: day.upper, week: week)
            let declared = d.declared.contains(i)
            let fast = !declared && Store.tooFast(d.times, block: i, b: b, fmt: f)
            for x in b.ex {
                let k = x + "|" + f
                let real = actual(x, d)
                guard let r = d.res[k] ?? Store.partial(d.times, block: i, ex: real, b: b) else { continue }
                let kg = d.kg[k] ?? startKg(real, f) ?? 0
                entries.append(Entry(ex: real, fmt: f, kg: kg, ok: r.state == "ok", step: i, res: r.state,
                                     last: r.last, why: r.why, feel: r.feel, fast: fast && r.state != "skip" ? true : nil,
                                     decl: declared && !d.confirmed ? true : nil))
                entries[entries.count - 1].kcal = r.kcal
                entries[entries.count - 1].resist = r.resist
                entries[entries.count - 1].mins = r.mins
                entries[entries.count - 1].km = r.km
            }
        }
        var log = LogItem(id: date + "-" + day.id, date: date, day: day.id, week: week, entries: entries)
        // Étapes récompensées d'abord, dans l'ordre où elles ont été terminées, puis les autres
        let steps = Set(entries.compactMap(\.step))
        log.order = d.rewarded.filter(steps.contains) + steps.subtracting(d.rewarded).sorted()
        let real = d.times.filter { !$0.warm }
        log.start = d.started ?? d.times.map(\.s).min()
        log.end = live ? Date() : (d.lastActivity ?? log.start)
        if let s = log.start, let e = log.end, e > s { log.active = max(0, e.timeIntervalSince(s) - d.pausedSecs) }
        if !real.isEmpty { log.timing = Store.timing(d.times) }
        let warm = d.times.filter(\.warm).reduce(0.0) { $0 + max(0, ($1.e ?? $1.s).timeIntervalSince($1.s)) }
        if warm >= Double(P.warmMin) { log.warm = Int(warm) }
        return log
    }
}
