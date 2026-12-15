import Foundation
import Observation

/// Une charge enregistrée pour un exercice d'une séance.
struct Entry: Codable, Hashable {
    var ex: String
    var fmt: String
    var kg: Double
    var ok: Bool
    /// Étape (index dans la séance) à laquelle l'exercice appartenait
    var step: Int? = nil
    /// "ok" = toutes les séries réussies, "part" = en partie, "skip" = pas fait
    var res: String? = nil
    /// En partie : dernière série réussie par cycle (3…7), ou nombre de séries pour Force/classique
    var last: [Int]? = nil
    /// Pas fait : raison facultative
    var why: String? = nil
    /// Ressenti : 0 trop facile, 1 facile, 2 normal, 3 difficile, 4 très difficile
    var feel: Int? = nil
    /// Étape validée en moins de la moitié de son temps prévu : enregistrée, mais sans XP ni record
    var fast: Bool? = nil

    init(ex: String, fmt: String, kg: Double, ok: Bool, step: Int? = nil, res: String? = nil,
         last: [Int]? = nil, why: String? = nil, feel: Int? = nil, fast: Bool? = nil) {
        self.ex = ex; self.fmt = fmt; self.kg = kg; self.ok = ok; self.step = step
        self.res = res; self.last = last; self.why = why; self.feel = feel; self.fast = fast
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ex = try c.decode(String.self, forKey: .ex)
        fmt = try c.decode(String.self, forKey: .fmt)
        kg = try c.decode(Double.self, forKey: .kg)
        ok = (try? c.decode(Bool.self, forKey: .ok)) ?? false
        step = try? c.decode(Int.self, forKey: .step)
        res = try? c.decode(String.self, forKey: .res)
        last = try? c.decode([Int].self, forKey: .last)
        why = try? c.decode(String.self, forKey: .why)
        feel = try? c.decode(Int.self, forKey: .feel)
        fast = try? c.decode(Bool.self, forKey: .fast)
    }
    /// Résultat, y compris pour les anciennes séances (avant la v2 : seulement « réussi » ou non)
    var result: String { res ?? (ok ? "ok" : "part") }
}

struct LogItem: Codable, Identifiable, Hashable {
    var id: String
    var date: String
    var day: String
    var week: String
    var entries: [Entry]
    /// Début et fin de la séance, temps actif (sans les pauses)
    var start: Date? = nil
    var end: Date? = nil
    var active: Double? = nil
    /// Durées par étape : total, séries et repos (secondes)
    var timing: [BlockTiming]? = nil
    /// Séance clôturée automatiquement (pas terminée à la main)
    var auto: Bool? = nil
}

struct BlockTiming: Codable, Hashable {
    var step: Int
    var total: Int
    var work: [Int]
    var rest: [Int]
}

/// Chronométrage d'une série ou d'un repos pendant la séance
struct TimeMark: Codable, Hashable {
    var b: Int
    var x: String
    var l: String
    var w: Bool
    var warm: Bool
    var s: Date
    var e: Date?
}

/// Remontée progressive des charges après une longue pause
struct Ramp: Codable, Hashable {
    var target: Double
    var inc: Double
    var since: String
}

struct Weigh: Codable, Identifiable, Hashable {
    var id: String
    var date: String
    var kg: Double
    var source: String? = nil   // nil = saisie dans l'app, "sante" = importée de Santé
}

/// Résultat d'un exercice pendant la séance en cours.
struct ExRes: Codable, Hashable {
    var state: String           // "ok", "part", "skip"
    var last: [Int]? = nil
    var why: String? = nil
    var feel: Int? = nil
}

struct Draft: Codable {
    var started: Date? = nil
    var kg: [String: Double] = [:]
    var res: [String: ExRes] = [:]
    /// Remplacements pour cette séance : exercice prévu → exercice fait
    var swap: [String: String] = [:]
    /// Étapes déjà récompensées (pour ne montrer les XP qu'une fois)
    var rewarded: [Int] = []
    /// Suggestions de charge déjà traitées pour cette séance
    var advised: Bool = false
    /// Chronométrage des séries et des repos
    var times: [TimeMark] = []
    /// Temps passé en pause (secondes)
    var pausedSecs: Double = 0
    /// Échauffement fait ou passé
    var warmDone: Bool = false

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        started = try? c.decode(Date.self, forKey: .started)
        kg = (try? c.decode([String: Double].self, forKey: .kg)) ?? [:]
        res = (try? c.decode([String: ExRes].self, forKey: .res)) ?? [:]
        swap = (try? c.decode([String: String].self, forKey: .swap)) ?? [:]
        rewarded = (try? c.decode([Int].self, forKey: .rewarded)) ?? []
        advised = (try? c.decode(Bool.self, forKey: .advised)) ?? false
        times = (try? c.decode([TimeMark].self, forKey: .times)) ?? []
        pausedSecs = (try? c.decode(Double.self, forKey: .pausedSecs)) ?? 0
        warmDone = (try? c.decode(Bool.self, forKey: .warmDone)) ?? false
    }
    var isEmpty: Bool { started == nil && kg.isEmpty && res.isEmpty && times.isEmpty }
    /// Séries déjà faites (hors échauffement)
    var doneSets: Int { times.filter { $0.w && !$0.warm && $0.e != nil }.count }
}

struct CoachSave: Codable {
    var date: String
    var day: String
    var week: String
    var block: Int
    var at: Int
    var end: Date?
    var paused: Double? = nil
    var free: Int? = nil
    /// Les étapes incluent l'échauffement
    var warm: Bool? = nil
}

struct Profile: Codable, Hashable {
    var name: String = ""
    var hasPhoto: Bool = false
    /// "h" ou "f" : planche anatomique affichée
    var sex: String? = nil
}

struct DataFile: Codable {
    var logs: [LogItem] = []
    var weights: [Weigh] = []
    var flip: Bool = false
    var drafts: [String: Draft] = [:]
    var coach: CoachSave? = nil
    var rappels: [Rappel] = []
    var program: [Day]? = nil
    var customEx: [String: String] = [:]
    var profile = Profile()
    var skin: String = "acier"
    var seenLevel: Int = 0
    var pauseUntil: Date? = nil
    /// Semaine A/B du cycle en cours (change quand les séances du programme sont toutes faites)
    var cycleWeek: String? = nil
    /// Jour où l'app a déjà demandé comment reprendre après une pause
    var pauseAsked: String? = nil
    var ramps: [String: Ramp] = [:]
    /// Séance clôturée automatiquement dont le résumé reste à montrer
    var summary: String? = nil

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        logs = (try? c.decode([LogItem].self, forKey: .logs)) ?? []
        weights = (try? c.decode([Weigh].self, forKey: .weights)) ?? []
        flip = (try? c.decode(Bool.self, forKey: .flip)) ?? false
        drafts = (try? c.decode([String: Draft].self, forKey: .drafts)) ?? [:]
        coach = try? c.decode(CoachSave.self, forKey: .coach)
        rappels = ((try? c.decode([Rappel].self, forKey: .rappels)) ?? []).map(\.sanitized)
        customEx = Store.cleanCustom((try? c.decode([String: String].self, forKey: .customEx)) ?? [:])
        program = try? c.decode([Day].self, forKey: .program)
        profile = (try? c.decode(Profile.self, forKey: .profile)) ?? Profile()
        skin = (try? c.decode(String.self, forKey: .skin)) ?? "acier"
        seenLevel = (try? c.decode(Int.self, forKey: .seenLevel)) ?? 0
        pauseUntil = try? c.decode(Date.self, forKey: .pauseUntil)
        let cw = try? c.decode(String.self, forKey: .cycleWeek)
        cycleWeek = (cw == "A" || cw == "B") ? cw : nil
        pauseAsked = try? c.decode(String.self, forKey: .pauseAsked)
        ramps = (try? c.decode([String: Ramp].self, forKey: .ramps)) ?? [:]
        summary = try? c.decode(String.self, forKey: .summary)
    }
}

struct ExportFile: Codable {
    var v: Int?
    var logs: [LogItem]?
    var weights: [Weigh]?
    var customEx: [String: String]?
    var program: [Day]?
}

struct WeekPoint: Identifiable {
    var id: Date { date }
    var date: Date
    var kg: Double
}

enum D {
    static let f: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    static func date(_ s: String) -> Date { f.date(from: s) ?? Date() }
    static func string(_ d: Date) -> String { f.string(from: d) }
    static func label(_ s: String) -> String {
        date(s).formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }
}

/// Suggestion de charge pour la prochaine séance.
struct Advice: Identifiable, Hashable {
    var id: String { key }
    var key: String
    var ex: String
    var fmt: String
    var from: Double
    var to: Double
    var reason: String
    var feels: [Int?]
}

@Observable
final class Store {
    static let shared = Store()

    var data = DataFile()
    @ObservationIgnored private let dir: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    private var url: URL { dir.appendingPathComponent("muscu37.json") }
    var photoURL: URL { dir.appendingPathComponent("profil.jpg") }

    static var isUITest: Bool { ProcessInfo.processInfo.arguments.contains("-uitest") }

    init() {
        if Store.isUITest {
            UserDefaults.standard.set(true, forKey: "sound")
            UserDefaults.standard.set(true, forKey: "haptics")
            UserDefaults.standard.set(ProcessInfo.processInfo.arguments.contains("-warmup"), forKey: "warmup")
            UserDefaults.standard.set(true, forKey: "memoHintSeen")
            data.profile.name = "Yen"
            save()
        } else {
            load()
        }
        applyProgram()
        closeStaleDrafts()
    }

    func load() {
        if let d = try? Data(contentsOf: url), let f = try? JSONDecoder().decode(DataFile.self, from: d) {
            data = f
        }
    }

    func save() {
        if let d = try? JSONEncoder().encode(data) {
            // Chiffré par iOS ; lisible par l'app une fois le téléphone déverrouillé après démarrage,
            // pour que le coach puisse enregistrer sa position même si l'écran se verrouille.
            try? d.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }

    // MARK: Programme modifiable

    func applyProgram() {
        P.custom = data.customEx
        let p = (data.program ?? P.defaultDays).filter { d in P.defaultDays.contains { $0.id == d.id } }
        P.program = p.count == P.defaultDays.count ? p : P.defaultDays
    }

    var program: [Day] { P.program }

    func setProgram(_ days: [Day]) {
        data.program = days
        applyProgram()
        save()
    }

    func resetProgram() {
        data.program = nil
        applyProgram()
        save()
    }

    @discardableResult
    func addCustom(_ name: String) -> String? {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty, n.count <= 40, data.customEx.count < 200 else { return nil }
        let id = "c_" + String(UUID().uuidString.prefix(8))
        data.customEx[id] = n
        applyProgram()
        save()
        return id
    }

    static func cleanCustom(_ m: [String: String]) -> [String: String] {
        var out: [String: String] = [:]
        for (k, v) in m.prefix(200) where P.validId(k) && k.hasPrefix("c_") {
            let n = v.trimmingCharacters(in: .whitespacesAndNewlines)
            if !n.isEmpty { out[k] = String(n.prefix(40)) }
        }
        return out
    }

    // MARK: Séance du jour

    static func today() -> String { D.string(Date()) }

    /// Semaine A/B : suit le cycle des séances (pas le calendrier)
    var week: String {
        if let w = data.cycleWeek { return w }
        let w = Calendar(identifier: .iso8601).component(.weekOfYear, from: Date())
        return ((w % 2 == 1) != data.flip) ? "A" : "B"
    }

    func toggleWeek() {
        data.cycleWeek = week == "A" ? "B" : "A"
        save()
    }

    // MARK: File des séances

    /// Séances terminées (au moins un exercice fait), de la plus ancienne à la plus récente
    var doneLogs: [LogItem] { data.logs.filter { $0.entries.contains { $0.result != "skip" } }.sorted { $0.id < $1.id } }

    /// Prochaine séance : celle qui suit la dernière faite, quel que soit le jour
    func nextDayId() -> String {
        let days = P.days
        guard let last = doneLogs.last, let i = days.firstIndex(where: { $0.id == last.day }) else { return days.first?.id ?? "lun" }
        return days[(i + 1) % days.count].id
    }

    /// Jours écoulés depuis la dernière séance (nil si aucune)
    func daysSinceLast(_ now: Date = Date()) -> Int? {
        guard let l = doneLogs.last else { return nil }
        return Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: D.date(l.date)),
                                               to: Calendar.current.startOfDay(for: now)).day
    }

    /// Après plus de 7 jours sans séance, l'app demande une fois par jour comment reprendre
    var needsReturnPrompt: Bool { (daysSinceLast() ?? 0) > 7 && data.pauseAsked != Store.today() && openSession() == nil }

    func markReturnAsked() {
        data.pauseAsked = Store.today()
        save()
    }

    func restartCycle() {
        data.cycleWeek = "A"
        save()
    }

    /// Baisse conseillée après une pause : 2 % par semaine, au moins 10 %, au plus 40 %, à partir de 14 jours
    static func detrainPct(days: Int) -> Int? {
        guard days >= 14 else { return nil }
        return min(40, max(10, 2 * (days / 7)))
    }

    func detrainAdvices(day: Day, week: String, pct: Int) -> [Advice] {
        var out: [Advice] = []
        for b in day.blocks(week) {
            let f = P.fmt(b, upper: day.upper, week: week)
            for x in b.ex {
                guard let from = last(x, f)?.entry.kg, from > 0 else { continue }
                let st = P.step(x)
                let to = max(st, ((from * (1 - Double(pct) / 100)) / st).rounded(.down) * st)
                guard to < from else { continue }
                out.append(Advice(key: x + "|" + f, ex: x, fmt: f, from: from, to: to,
                                  reason: String(localized: "Reprise : −\(pct) % pour retrouver tes sensations."), feels: []))
            }
        }
        return out
    }

    /// Applique la baisse aujourd'hui, puis remonte vers l'ancienne charge en (semaines d'arrêt ÷ 2) séances
    func applyDetrain(_ advices: [Advice], day: String, week: String, days: Int) {
        var d = draft(day, week)
        let n = max(1, days / 14)
        for a in advices {
            d.kg[a.key] = a.to
            let st = P.step(a.ex)
            let inc = max(st, (((a.from - a.to) / Double(n)) / st).rounded(.up) * st)
            data.ramps[a.key] = Ramp(target: a.from, inc: inc, since: Store.today())
        }
        d.advised = true
        setDraft(d, day, week)
    }

    private func draftKey(_ day: String, _ week: String) -> String { Store.today() + day + week }

    func draft(_ day: String, _ week: String) -> Draft { data.drafts[draftKey(day, week)] ?? Draft() }

    func setDraft(_ d: Draft, _ day: String, _ week: String) {
        let t = Store.today()
        if data.drafts.keys.contains(where: { !$0.hasPrefix(t) }) { closeStaleDrafts(save: false) }
        data.drafts[draftKey(day, week)] = d
        save()
    }

    /// Une séance commencée un autre jour et jamais terminée est enregistrée telle quelle (en partie),
    /// puis son résumé est montré une fois.
    func closeStaleDrafts(save doSave: Bool = true) {
        let t = Store.today()
        for (k, d) in data.drafts where !k.hasPrefix(t) && k.count > 11 {
            let date = String(k.prefix(10))
            let rest = String(k.dropFirst(10))
            let day = String(rest.dropLast()), wk = String(rest.suffix(1))
            guard Store.validDate(date), P.defaultDays.contains(where: { $0.id == day }), ["A", "B"].contains(wk),
                  !data.logs.contains(where: { $0.id == date + "-" + day }) else { continue }
            var log = buildLog(day: P.day(day), week: wk, d, date: date)
            guard !log.entries.isEmpty else { continue }
            log.auto = true
            data.logs.append(log)
            data.summary = log.id
            advanceCycle(after: log)
        }
        data.drafts = data.drafts.filter { $0.key.hasPrefix(t) }
        if let c = data.coach, c.date != t { data.coach = nil }
        if doSave { save() }
    }

    private func advanceCycle(after log: LogItem) {
        guard log.day == P.days.last?.id else { return }
        data.cycleWeek = log.week == "A" ? "B" : "A"
    }

    /// Termine la séance : enregistre ce qui est fait (séries en cours comprises)
    @discardableResult
    func finishSession(day: Day, week: String) -> LogItem? {
        let d = draft(day.id, week)
        let log = buildLog(day: day, week: week, d)
        guard !log.entries.isEmpty else { return nil }
        data.logs.removeAll { $0.id == log.id }
        data.logs.append(log)
        advanceCycle(after: log)
        if data.coach?.day == day.id { data.coach = nil }
        setDraft(Draft(), day.id, week)
        return log
    }

    /// Abandonne la séance sans rien enregistrer
    func abandonSession(day: String, week: String) {
        data.coach = nil
        setDraft(Draft(), day, week)
    }

    /// Séance commencée aujourd'hui et pas encore enregistrée (pour proposer de la reprendre)
    func openSession() -> (day: String, week: String, draft: Draft)? {
        let t = Store.today()
        if let c = data.coach, c.date == t, c.free == nil { return (c.day, c.week, draft(c.day, c.week)) }
        for (k, d) in data.drafts where k.hasPrefix(t) && d.started != nil && (!d.res.isEmpty || d.doneSets > 0) {
            let rest = String(k.dropFirst(t.count))
            guard rest.count > 1 else { continue }
            let day = String(rest.dropLast()), wk = String(rest.suffix(1))
            if data.logs.contains(where: { $0.id == t + "-" + day }) { continue }
            return (day, wk, d)
        }
        return nil
    }

    /// Exercice réellement fait (prévu ou remplaçant)
    func actual(_ x: String, _ d: Draft) -> String { d.swap[x] ?? x }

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
                               work: m.filter(\.w).map(secs), rest: m.filter { !$0.w }.map(secs))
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

    func buildLog(day: Day, week: String, _ d: Draft, date: String = Store.today()) -> LogItem {
        var entries: [Entry] = []
        for (i, b) in day.blocks(week).enumerated() {
            let f = P.fmt(b, upper: day.upper, week: week)
            let fast = Store.tooFast(d.times, block: i, b: b, fmt: f)
            for x in b.ex {
                let k = x + "|" + f
                let real = actual(x, d)
                guard let r = d.res[k] ?? Store.partial(d.times, block: i, ex: real, b: b) else { continue }
                let kg = d.kg[k] ?? startKg(real, f) ?? 0
                entries.append(Entry(ex: real, fmt: f, kg: kg, ok: r.state == "ok", step: i, res: r.state,
                                     last: r.last, why: r.why, feel: r.feel, fast: fast && r.state != "skip" ? true : nil))
            }
        }
        var log = LogItem(id: date + "-" + day.id, date: date, day: day.id, week: week, entries: entries)
        let real = d.times.filter { !$0.warm }
        log.start = d.started ?? d.times.map(\.s).min()
        log.end = date == Store.today() ? Date() : (d.times.compactMap(\.e).max() ?? log.start)
        if let s = log.start, let e = log.end, e > s { log.active = max(0, e.timeIntervalSince(s) - d.pausedSecs) }
        if !real.isEmpty { log.timing = Store.timing(d.times) }
        return log
    }

    func saveLog(_ l: LogItem) {
        data.logs.removeAll { $0.id == l.id }
        data.logs.append(l)
        save()
    }

    func log(_ id: String) -> LogItem? { data.logs.first { $0.id == id } }

    func deleteLog(_ id: String) {
        data.logs.removeAll { $0.id == id }
        save()
    }

    func addWeight(_ kg: Double, on date: Date) {
        let s = D.string(date)
        data.weights.removeAll { $0.id == s }
        data.weights.append(Weigh(id: s, date: s, kg: kg))
        save()
    }

    func saveRappel(_ r: Rappel) {
        let s = r.sanitized
        if let i = data.rappels.firstIndex(where: { $0.id == s.id }) { data.rappels[i] = s } else { data.rappels.append(s) }
        save()
        RappelPlanner.reschedule(data.rappels)
    }

    func deleteRappel(_ id: String) {
        data.rappels.removeAll { $0.id == id }
        save()
        RappelPlanner.reschedule(data.rappels)
    }

    /// Fusionne les pesées de Santé : une saisie manuelle du même jour reste prioritaire ; valeurs bornées.
    static func merge(_ current: [Weigh], with sante: [Weigh]) -> [Weigh] {
        var byDate: [String: Weigh] = [:]
        for w in current { byDate[w.date] = w }
        for w in sante where validDate(w.date) && w.kg.isFinite && w.kg > 20 && w.kg < 300 {
            if let e = byDate[w.date], e.source == nil { continue }
            byDate[w.date] = Weigh(id: w.date, date: w.date, kg: (w.kg * 10).rounded() / 10, source: "sante")
        }
        return byDate.values.sorted { $0.date < $1.date }
    }

    func deleteWeight(_ id: String) {
        data.weights.removeAll { $0.id == id }
        save()
    }

    func weekly() -> [WeekPoint] {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        var groups: [Date: [Double]] = [:]
        for w in data.weights {
            let d = D.date(w.date)
            let start = cal.dateInterval(of: .weekOfYear, for: d)?.start ?? d
            groups[start, default: []].append(w.kg)
        }
        return groups.map { WeekPoint(date: $0.key, kg: (($0.value.reduce(0, +) / Double($0.value.count)) * 10).rounded() / 10) }
            .sorted { $0.date < $1.date }
    }

    var exerciseKeys: [String] {
        var seen: [String] = []
        for l in sortedLogs {
            for e in l.entries where e.result != "skip" {
                let k = e.ex + "|" + e.fmt
                if !seen.contains(k) { seen.append(k) }
            }
        }
        return seen
    }

    // MARK: Suggestions de charge

    /// Règle : on ne monte pas chaque semaine. On monte après 3 séances « faciles » réussies
    /// à la même charge sur au moins 2 semaines, ou après une séance « trop facile » réussie.
    /// On baisse après 2 séances « très difficiles » ou incomplètes de suite. Sinon on garde.
    static func advise(ex: String, fmt: String, history: [(date: String, e: Entry)]) -> Advice? {
        let h = history.filter { $0.e.result != "skip" }
        guard let lastOne = h.last else { return nil }
        let kg = lastOne.e.kg
        let run = Array(h.reversed().prefix { $0.e.kg == kg }.reversed())
        let step = P.step(ex)
        let key = ex + "|" + fmt
        let feels = run.suffix(4).map { $0.e.feel }
        if lastOne.e.result == "ok" && lastOne.e.feel == 0 {
            return Advice(key: key, ex: ex, fmt: fmt, from: kg, to: kg + step,
                          reason: String(localized: "Tout réussi et jugé trop facile la dernière fois."), feels: feels)
        }
        let last3 = Array(run.suffix(3))
        if last3.count == 3, last3.allSatisfy({ $0.e.result == "ok" && ($0.e.feel ?? 2) <= 1 }),
           let first = run.first,
           D.date(lastOne.date).timeIntervalSince(D.date(first.date)) >= 13 * 86_400 {
            return Advice(key: key, ex: ex, fmt: fmt, from: kg, to: kg + step,
                          reason: String(localized: "À \(nf(kg)) kg depuis plus de 2 semaines, tout réussi et jugé facile 3 fois de suite."),
                          feels: feels)
        }
        let last2 = Array(h.suffix(2))
        if last2.count == 2, last2.allSatisfy({ $0.e.kg == kg && ($0.e.feel == 4 || $0.e.result == "part") }) {
            let down = max(step, ((kg * 0.9) / step).rounded(.down) * step)
            return Advice(key: key, ex: ex, fmt: fmt, from: kg, to: min(down, max(kg - step, 0)),
                          reason: String(localized: "Très difficile ou séries ratées 2 séances de suite."), feels: feels)
        }
        return nil
    }

    func history(_ ex: String, _ fmt: String) -> [(date: String, e: Entry)] {
        data.logs.sorted { $0.id < $1.id }.flatMap { l in
            l.entries.filter { $0.ex == ex && $0.fmt == fmt }.map { (date: l.date, e: $0) }
        }
    }

    func advices(day: Day, week: String) -> [Advice] {
        var out: [Advice] = []
        for b in day.blocks(week) {
            let f = P.fmt(b, upper: day.upper, week: week)
            for x in b.ex {
                if let a = Store.advise(ex: x, fmt: f, history: history(x, f)) { out.append(a) }
            }
        }
        return out
    }

    // MARK: Progression, rangs et skins

    var progression: Progression { Rewards.compute(data.logs) }

    func equip(_ skin: String) {
        guard Skins.all.contains(where: { $0.id == skin }), Skins.unlocked(skin, progression) else { return }
        data.skin = skin
        save()
    }

    // MARK: Sauvegarde

    func exportJSON() -> String {
        let e = ExportFile(v: 2, logs: data.logs, weights: data.weights, customEx: data.customEx, program: data.program)
        guard let d = try? JSONEncoder().encode(e) else { return "{}" }
        return String(decoding: d, as: UTF8.self)
    }

    // MARK: Validation des données importées (OWASP Mobile M4)

    static let maxImportBytes = 2_000_000
    private static let dateRx = try! NSRegularExpression(pattern: "^\\d{4}-\\d{2}-\\d{2}$")
    private static let fmts: Set<String> = ["37", "cl", "4×5", "4×8"]
    private static let results: Set<String> = ["ok", "part", "skip"]

    static func validDate(_ s: String) -> Bool {
        s.count == 10
            && dateRx.firstMatch(in: s, range: NSRange(location: 0, length: s.utf16.count)) != nil
            && D.f.date(from: s) != nil
    }
    static func clampKg(_ v: Double) -> Double? {
        guard v.isFinite, v >= 0, v <= 500 else { return nil }
        return (v * 10).rounded() / 10
    }
    private static func clean(_ l: LogItem) -> LogItem? {
        guard validDate(l.date), P.defaultDays.contains(where: { $0.id == l.day }), ["A", "B"].contains(l.week) else { return nil }
        let entries = l.entries.prefix(60).compactMap { e -> Entry? in
            guard P.known(e.ex), fmts.contains(e.fmt), let kg = clampKg(e.kg) else { return nil }
            let res = e.res.flatMap { results.contains($0) ? $0 : nil }
            let last = e.last.map { Array($0.prefix(4).map { min(max($0, 0), 10) }) }
            let why = e.why.map { String($0.prefix(40)) }
            let feel = e.feel.flatMap { (0...4).contains($0) ? $0 : nil }
            let step = e.step.flatMap { (0...30).contains($0) ? $0 : nil }
            return Entry(ex: e.ex, fmt: e.fmt, kg: kg, ok: res.map { $0 == "ok" } ?? e.ok, step: step,
                         res: res, last: last, why: why, feel: feel)
        }
        return LogItem(id: l.date + "-" + l.day, date: l.date, day: l.day, week: l.week, entries: entries)
    }
    private static func clean(_ w: Weigh) -> Weigh? {
        guard validDate(w.date), w.kg.isFinite, w.kg > 20, w.kg < 300 else { return nil }
        return Weigh(id: w.date, date: w.date, kg: (w.kg * 10).rounded() / 10)
    }

    func importJSON(_ s: String) -> Int? {
        guard s.utf8.count <= Store.maxImportBytes,
              let d = s.data(using: .utf8),
              let e = try? JSONDecoder().decode(ExportFile.self, from: d) else { return nil }
        if let c = e.customEx {
            for (k, v) in Store.cleanCustom(c) where data.customEx.count < 200 { data.customEx[k] = v }
            applyProgram()
        }
        let logs = (e.logs ?? []).prefix(5000).compactMap { Store.clean($0) }
        let weights = (e.weights ?? []).prefix(5000).compactMap { Store.clean($0) }
        for l in logs {
            data.logs.removeAll { $0.id == l.id }
            data.logs.append(l)
        }
        for w in weights {
            data.weights.removeAll { $0.id == w.id }
            data.weights.append(w)
        }
        if let p = e.program, p.count == P.defaultDays.count,
           p.allSatisfy({ d in P.defaultDays.contains { $0.id == d.id } && d.plan.count <= 20 && d.plan.allSatisfy { $0.ex.allSatisfy(P.known) } }) {
            data.program = p
            applyProgram()
        }
        save()
        return logs.count
    }
}
