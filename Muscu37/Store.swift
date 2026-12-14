import Foundation
import Observation

struct Entry: Codable, Hashable {
    var ex: String
    var fmt: String
    var kg: Double
    var ok: Bool

    init(ex: String, fmt: String, kg: Double, ok: Bool) {
        self.ex = ex; self.fmt = fmt; self.kg = kg; self.ok = ok
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ex = try c.decode(String.self, forKey: .ex)
        fmt = try c.decode(String.self, forKey: .fmt)
        kg = try c.decode(Double.self, forKey: .kg)
        ok = (try? c.decode(Bool.self, forKey: .ok)) ?? false
    }
}

struct LogItem: Codable, Identifiable, Hashable {
    var id: String
    var date: String
    var day: String
    var week: String
    var entries: [Entry]
}

struct Weigh: Codable, Identifiable, Hashable {
    var id: String
    var date: String
    var kg: Double
    var source: String? = nil   // nil = saisie dans l'app, "sante" = importée de Santé
}

struct Draft: Codable {
    var started: Date? = nil
    var done: [Int] = []
    var kg: [String: Double] = [:]
    var ok: [String: Bool] = [:]
}

struct CoachSave: Codable {
    var date: String
    var day: String
    var week: String
    var block: Int
    var at: Int
    var end: Date?
}

struct DataFile: Codable {
    var logs: [LogItem] = []
    var weights: [Weigh] = []
    var flip: Bool = false
    var drafts: [String: Draft] = [:]
    var coach: CoachSave? = nil
    var rappels: [Rappel] = []

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        logs = (try? c.decode([LogItem].self, forKey: .logs)) ?? []
        weights = (try? c.decode([Weigh].self, forKey: .weights)) ?? []
        flip = (try? c.decode(Bool.self, forKey: .flip)) ?? false
        drafts = (try? c.decode([String: Draft].self, forKey: .drafts)) ?? [:]
        coach = try? c.decode(CoachSave.self, forKey: .coach)
        rappels = ((try? c.decode([Rappel].self, forKey: .rappels)) ?? []).map(\.sanitized)
    }
}

struct ExportFile: Codable {
    var v: Int?
    var logs: [LogItem]?
    var weights: [Weigh]?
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

@Observable
final class Store {
    var data = DataFile()
    @ObservationIgnored private let url: URL = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("muscu37.json")

    static var isUITest: Bool { ProcessInfo.processInfo.arguments.contains("-uitest") }

    init() {
        if Store.isUITest {
            UserDefaults.standard.set(true, forKey: "sound")
            UserDefaults.standard.set(true, forKey: "haptics")
            save()
        } else {
            load()
        }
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

    static func today() -> String { D.string(Date()) }

    var week: String {
        let w = Calendar(identifier: .iso8601).component(.weekOfYear, from: Date())
        return ((w % 2 == 1) != data.flip) ? "A" : "B"
    }

    private func draftKey(_ day: String, _ week: String) -> String { Store.today() + day + week }

    func draft(_ day: String, _ week: String) -> Draft { data.drafts[draftKey(day, week)] ?? Draft() }

    func setDraft(_ d: Draft, _ day: String, _ week: String) {
        let t = Store.today()
        data.drafts = data.drafts.filter { $0.key.hasPrefix(t) }
        data.drafts[draftKey(day, week)] = d
        save()
    }

    var sortedLogs: [LogItem] { data.logs.sorted { $0.id > $1.id } }

    func last(_ ex: String, _ fmt: String) -> (entry: Entry, date: String)? {
        for l in sortedLogs {
            if let e = l.entries.first(where: { $0.ex == ex && $0.fmt == fmt }) { return (e, l.date) }
        }
        return nil
    }

    func saveLog(_ l: LogItem) {
        data.logs.removeAll { $0.id == l.id }
        data.logs.append(l)
        save()
    }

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
            for e in l.entries {
                let k = e.ex + "|" + e.fmt
                if !seen.contains(k) { seen.append(k) }
            }
        }
        return seen
    }

    func exportJSON() -> String {
        let e = ExportFile(v: 1, logs: data.logs, weights: data.weights)
        guard let d = try? JSONEncoder().encode(e) else { return "{}" }
        return String(decoding: d, as: UTF8.self)
    }

    // MARK: Validation des données importées (OWASP Mobile M4)

    static let maxImportBytes = 2_000_000
    private static let dateRx = try! NSRegularExpression(pattern: "^\\d{4}-\\d{2}-\\d{2}$")
    private static let fmts: Set<String> = ["37", "cl", "4×5", "4×8"]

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
        guard validDate(l.date), P.days.contains(where: { $0.id == l.day }), ["A", "B"].contains(l.week) else { return nil }
        let entries = l.entries.prefix(60).compactMap { e -> Entry? in
            guard P.names[e.ex] != nil, fmts.contains(e.fmt), let kg = clampKg(e.kg) else { return nil }
            return Entry(ex: e.ex, fmt: e.fmt, kg: kg, ok: e.ok)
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
        save()
        return logs.count
    }
}
