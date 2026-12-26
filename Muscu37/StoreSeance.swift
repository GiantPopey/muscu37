import Foundation

extension Draft {
    /// Au-delà, l'absence d'action ne compte ni dans la durée ni dans les calories
    static let inactif: TimeInterval = 30 * 60

    /// Plus de 30 min sans action depuis `avant` : ce temps est déduit, depuis la dernière série finie jusqu'à maintenant.
    /// Des étapes viennent d'être déclarées faites pendant l'absence : `Store.declare` compte leur durée prévue.
    mutating func deduire(depuis avant: Draft, jusque: Date?, now: Date = Date()) {
        if declared.count > avant.declared.count {
            coupures.removeAll { now.timeIntervalSince($0.e) < Draft.inactif }
            return
        }
        guard avant.started != nil, let action = avant.lastActivity,
              now.timeIntervalSince(max(action, min(jusque ?? action, now))) >= Draft.inactif,
              let debut = avant.debutAbsence(jusque: jusque, now: now), debut < now else { return }
        coupures.append(Coupure(s: debut, e: now))
        // Une pause du coach pendant ce temps n'est pas déduite deux fois
        pausedSecs = max(avant.pausedSecs, pausedSecs - now.timeIntervalSince(debut))
    }

    /// Dernière série finie, ou fin du repos ou du vélo qui tournait encore
    func debutAbsence(jusque: Date?, now: Date) -> Date? {
        guard let action = lastActivity else { return nil }
        let fin = min(jusque ?? action, now)
        return max(times.compactMap(\.e).max() ?? action, fin == action ? .distantPast : fin, coupures.last?.e ?? .distantPast)
    }
}

extension LogItem {
    /// Finie depuis moins de 24 h : elle reste affichée, cochée, sur Aujourd'hui
    func recente(_ now: Date = Date()) -> Bool { end.map { now.timeIntervalSince($0) < 24 * 3600 } ?? false }
}

/// Séance : rattrapage, records, durées et construction du journal (sorti de Store.swift en 2.10, sans changement de logique)
extension Store {
    // MARK: Rattrapage (séance restée ouverte)

    /// Séance restée ouverte sans action depuis au moins 30 min, pas encore rattrapée, avec des étapes non notées
    func catchUp(_ now: Date = Date()) -> (day: String, week: String, away: TimeInterval, blocks: [Int])? {
        guard let o = openSession(), o.draft.declaredAt == nil, let last = o.draft.lastActivity else { return nil }
        // Un vélo ou un repos tourne encore : ce n'est pas une absence (l'échauffement, chrono libre d'une heure, n'est pas une preuve)
        if let c = data.coach, c.day == o.day, c.week == o.week, let e = c.end, e > now, !(c.warm == true && c.at == 0) { return nil }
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

    /// Coach fermé tout seul : la série ouverte est retirée, un repos ou un vélo en pause s'arrête au début de la pause.
    /// Écrit sans passer par `setDraft` : ni heure de dernière action, ni inactivité déduite
    func fermerSansAction(day: String, week: String, pause: Date?) {
        let cle = draftKey(day, week)
        guard var d = data.drafts[cle], let i = d.times.lastIndex(where: { $0.e == nil }) else { return }
        if let pause, !d.times[i].w { d.times[i].e = max(pause, d.times[i].s) } else { d.times.remove(at: i) }
        data.drafts[cle] = d
        save()
    }

    /// Les étapes cochées tiennent-elles dans le temps d'absence ? (au moins la moitié de leur durée prévue)
    static func declarable(planned: [Double], away: TimeInterval) -> Bool { planned.reduce(0, +) * 0.5 <= away }

    /// Note les étapes faites hors de l'appli (une seule fois par séance)
    func declare(day: String, week: String, blocks: [Int], kg: [String: Double], confirmed: Bool, now: Date = Date()) {
        var d = draft(day, week)
        guard d.declaredAt == nil else { return }
        let dd = P.day(day), all = dd.blocks(week)
        let fin = data.coach.flatMap { $0.day == day && $0.week == week ? $0.end : nil }
        let absence = d.debutAbsence(jusque: fin, now: now)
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
        setDraft(d, day, week, now: now)
        // Durée : les étapes cochées comptent pour leur durée prévue, le reste de l'absence est déduit
        guard !blocks.isEmpty, let absence else { return }
        let reprise = absence.addingTimeInterval(blocks.filter { $0 < all.count }.reduce(0) { $0 + P.minutes(all[$1]) * 60 })
        guard reprise < now else { return }
        d = draft(day, week)
        d.coupures.append(Coupure(s: reprise, e: now))
        setDraft(d, day, week, now: now)
    }

    /// Décocher un exercice : on efface son résultat ET les séries que le coach avait notées,
    /// sinon la séance les reprenait à l'enregistrement (et l'XP restait)
    func clearResult(day: String, week: String, block: Int, ex: String, key: String) {
        var d = draft(day, week)
        let real = actual(ex, d)
        d.res[key] = nil
        d.times.removeAll { $0.b == block && $0.x == real && !$0.warm }
        d.rewarded.removeAll { $0 == block }
        d.gardees.removeAll { $0 == block }
        setDraft(d, day, week)
    }

    /// Partie du corps déjà échauffée dans cette séance : échauffement terminé, ou interrompu après 3 min,
    /// ou une étape de cette partie déjà commencée ou cochée à la main
    func echauffe(_ region: String, day: Day, week: String, _ d: Draft) -> Bool {
        if d.warmed.contains(region) { return true }
        let memes = day.blocks(week).enumerated().filter { P.region($0.element, dayUpper: day.upper) == region }
        let index = Set(memes.map(\.offset))
        let temps = d.times.filter { $0.warm && index.contains($0.b) }.reduce(0.0) { $0 + ($1.e ?? $1.s).timeIntervalSince($1.s) }
        return temps >= Double(P.warmMin)
            || d.times.contains { index.contains($0.b) && $0.w && !$0.warm && $0.e != nil }
            || memes.contains { m in m.element.ex.contains { ["ok", "part"].contains(d.res[$0 + "|" + P.fmt(m.element, upper: day.upper, week: week)]?.state) } }
    }

    // MARK: Étape abandonnée

    /// Garde les séries finies de l'étape : exercice réussi, « En partie », ou « Non fait » sans aucune série finie
    func garderEtape(day: String, week: String, block i: Int) {
        let dd = P.day(day), blocks = dd.blocks(week)
        guard i < blocks.count else { return }
        let b = blocks[i], f = P.fmt(b, upper: dd.upper, week: week)
        var d = draft(day, week)
        for x in b.ex {
            // Vélo : pas de séries, on garde les minutes pédalées
            if b.kind == .cardio {
                d.res[x + "|" + f] = ExRes(state: "part")
                d.res[x + "|" + f]?.mins = max(1, Store.minutesVelo(d.times, block: i))
            } else { d.res[x + "|" + f] = Store.partial(d.times, block: i, ex: actual(x, d), b: b) ?? ExRes(state: "skip") }
        }
        d.gardees.removeAll { $0 == i }
        if b.ex.contains(where: { d.res[$0 + "|" + f]?.state != "ok" }) { d.gardees.append(i) }
        setDraft(d, day, week)
    }

    /// Efface l'étape seulement (résultats, séries, charges) : elle repart avec les charges de la dernière fois
    func effacerEtape(day: String, week: String, block i: Int) {
        let dd = P.day(day), blocks = dd.blocks(week)
        guard i < blocks.count else { return }
        let b = blocks[i], f = P.fmt(b, upper: dd.upper, week: week)
        var d = draft(day, week)
        for x in b.ex { d.res[x + "|" + f] = nil; d.kg[x + "|" + f] = nil }
        d.times.removeAll { $0.b == i && !$0.warm }
        d.rewarded.removeAll { $0 == i }
        d.gardees.removeAll { $0 == i }
        setDraft(d, day, week)
    }

    /// Reprend une étape gardée en partie : place de la première série pas encore faite (0 pour une étape normale)
    func reprendreEtape(day: Day, week: String, block i: Int) -> Int {
        var d = draft(day.id, week)
        let blocks = day.blocks(week)
        guard i < blocks.count, d.gardees.contains(i) else { return 0 }
        let b = blocks[i], f = P.fmt(b, upper: day.upper, week: week)
        for x in b.ex { d.res[x + "|" + f] = nil }
        d.gardees.removeAll { $0 == i }
        setDraft(d, day.id, week)
        return placeSuivante(day: day, week: week, block: i)
    }

    /// Série qui suit la dernière finie de l'étape (0 si rien n'est fait)
    func placeSuivante(day: Day, week: String, block i: Int) -> Int {
        let blocks = day.blocks(week)
        guard i < blocks.count else { return 0 }
        let st = P.steps(blocks[i], fmt: P.fmt(blocks[i], upper: day.upper, week: week))
        let faites = draft(day.id, week).times.filter { $0.b == i && $0.w && !$0.warm && $0.e != nil }.compactMap(\.i)
        return st.indices.first { st[$0].work && $0 > faites.max() ?? -1 } ?? 0
    }

    /// Étapes faites d'une séance pas encore enregistrée
    func etapesFaites(day: String, week: String, _ d: Draft, on date: String? = nil) -> Int {
        let dd = P.day(day)
        return dd.blocks(week, on: date).filter { stepDone($0, fmt: P.fmt($0, upper: dd.upper, week: week), d) }.count
    }

    /// Séance enregistrée remise sous forme de brouillon, pour l'afficher cochée (lecture seule)
    func brouillon(de l: LogItem) -> Draft {
        var d = Draft()
        let day = P.day(l.day)
        for (i, b) in day.blocks(l.week, on: l.date).enumerated() {
            let f = P.fmt(b, upper: day.upper, week: l.week)
            let faits = l.entries.filter { $0.step == i && $0.extra != true }
            var autres = faits.filter { !b.ex.contains($0.ex) }
            for x in b.ex {
                let k = x + "|" + f
                var e = faits.first { $0.ex == x }
                if e == nil, !autres.isEmpty { e = autres.removeFirst(); d.swap[x] = e?.ex }
                var r = ExRes(state: e?.result ?? "skip", last: e?.last, why: e?.why, feel: e?.feel)
                if let e { d.kg[k] = e.kg; r.kcal = e.kcal; r.resist = e.resist; r.mins = e.mins; r.km = e.km }
                d.res[k] = r
            }
        }
        return d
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
        // 0 kg : charge jamais notée, pas une vraie charge
        guard let l = last(ex, fmt), l.entry.kg > 0 else { return P.defaults[ex] }
        let kg = l.entry.kg
        guard let r = data.ramps[ex + "|" + fmt], kg < r.target, l.date >= r.since else { return kg }
        if l.entry.feel == 0 { return r.target }
        if l.entry.feel == 4 || l.entry.result == "part" { return kg }
        return min(r.target, kg + r.inc)
    }

    /// Résultat d'un exercice d'après les séries chronométrées (séance interrompue)
    static func partial(_ marks: [TimeMark], block: Int, ex: String, b: Block) -> ExRes? {
        // Dans l'ordre de l'étape : une série refaite plus tard garde sa place
        let done = marks.filter { $0.b == block && $0.w && !$0.warm && $0.x == ex && $0.e != nil }.sorted { ($0.i ?? 0) < ($1.i ?? 0) }
        // Un côté à la fois : une série est finie quand les deux côtés sont faits
        let cotes = P.unCote(ex) ? 2 : 1
        if b.kind == .k37 {
            var cycles: [[Int]] = []
            for m in done {
                let n = Int(String(m.l.prefix { $0.isNumber })) ?? 0
                if let prev = cycles.last?.last, n >= prev { cycles[cycles.count - 1].append(n) } else { cycles.append([n]) }
            }
            // 3-4-5-6-7 : dernière série réussie = 2 + séries finies (une série sautée compte en moins)
            var last: [Int] = []
            for c in cycles.prefix(2) {
                var finies = 0
                for n in Set(c) where c.filter({ $0 == n }).count >= cotes { finies += 1 }
                last.append(2 + finies)
            }
            while last.last == 2 { last.removeLast() }
            guard !last.isEmpty else { return nil }
            let full = last.count == 2 && last.allSatisfy { $0 >= 7 }
            return ExRes(state: full ? "ok" : "part", last: full ? nil : last)
        }
        let n = b.kind == .heavy ? 4 : b.sets
        let sets = done.count / cotes
        guard sets > 0 else { return nil }
        return sets >= n ? ExRes(state: "ok") : ExRes(state: "part", last: [sets])
    }

    /// Minutes de vélo vraiment pédalées dans l'étape
    static func minutesVelo(_ marks: [TimeMark], block: Int, now: Date = Date()) -> Int {
        Int((marks.filter { $0.b == block && !$0.warm }.reduce(0.0) { $0 + max(0, ($1.e ?? now).timeIntervalSince($1.s)) } / 60).rounded())
    }

    /// Vélo arrêté avec la séance : ses minutes sont gardées (il n'a pas de séries)
    static func veloEnPartie(_ marks: [TimeMark], block: Int, b: Block) -> ExRes? {
        // Chrono resté ouvert (app fermée par iOS) : jamais plus que la durée prévue
        let ouvert = marks.contains { $0.b == block && !$0.warm && $0.e == nil }
        let m = min(minutesVelo(marks, block: block), ouvert ? Int(P.minutes(b)) : .max)
        guard m > 0 else { return nil }
        var r = ExRes(state: "part")
        r.mins = m
        return r
    }

    /// Durées par étape à partir des chronos
    static func timing(_ marks: [TimeMark], coupures: [Coupure] = []) -> [BlockTiming] {
        let real = marks.filter { !$0.warm && $0.e != nil }
        return Set(real.map(\.b)).sorted().map { b in
            let m = real.filter { $0.b == b }
            let start = m.map(\.s).min() ?? Date(), end = m.compactMap(\.e).max() ?? start
            // Sans l'inactivité tombée dedans
            func duree(_ s: Date, _ e: Date) -> Int {
                let vide = coupures.reduce(0.0) { $0 + max(0, min(e, $1.e).timeIntervalSince(max(s, $1.s))) }
                return Int((e.timeIntervalSince(s) - vide).rounded())
            }
            func secs(_ t: TimeMark) -> Int { duree(t.s, t.e ?? t.s) }
            return BlockTiming(step: b, total: duree(start, end),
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
                guard let r = d.res[k] ?? (b.kind == .cardio ? Store.veloEnPartie(d.times, block: i, b: b) : Store.partial(d.times, block: i, ex: real, b: b)) else { continue }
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
        if !d.coupures.isEmpty { log.coupures = d.coupures }
        if let t = log.duree, t > 0 { log.active = max(0, t - d.pausedSecs) }
        if !real.isEmpty { log.timing = Store.timing(d.times, coupures: d.coupures) }
        let warm = d.times.filter(\.warm).reduce(0.0) { $0 + max(0, ($1.e ?? $1.s).timeIntervalSince($1.s)) }
        if warm >= Double(P.warmMin) { log.warm = Int(warm) }
        return log
    }
}
