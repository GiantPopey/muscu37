import Foundation

/// Sauvegarde, import validé et restauration (sorti de Store.swift en 2.10, sans changement de logique)
extension Store {
    // MARK: Sauvegarde

    /// Sauvegarde des données choisies (séances, pesées, programme)
    func exportJSON(_ parts: Set<DataPart> = Set(DataPart.exportable)) -> String {
        let e = ExportFile(v: 2, logs: parts.contains(.seances) ? data.logs : nil,
                           weights: parts.contains(.pesees) ? data.weights : nil,
                           customEx: parts.contains(.programme) ? data.customEx : nil,
                           program: parts.contains(.programme) ? data.program : nil,
                           absences: parts.contains(.absences) ? data.absences : nil,
                           tempo: parts.contains(.seances) ? Tempo.echantillons() : nil,
                           reglages: parts.contains(.reglages) ? Reglages.lire() : nil)
        guard let d = try? JSONEncoder().encode(e) else { return "{}" }
        return String(decoding: d, as: UTF8.self)
    }

    // MARK: Validation des données importées (OWASP Mobile M4)

    static let maxImportBytes = 2_000_000
    private static let dateRx = try! NSRegularExpression(pattern: "^\\d{4}-\\d{2}-\\d{2}$")
    private static let fmts: Set<String> = ["37", "cl", "4×5", "4×8", "cardio", "cardioF"]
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
            let why = e.why.map { cleanText($0, max: 40) }.flatMap { $0.isEmpty ? nil : $0 }
            let feel = e.feel.flatMap { (0...4).contains($0) ? $0 : nil }
            let step = e.step.flatMap { (0...30).contains($0) ? $0 : nil }
            var x = Entry(ex: e.ex, fmt: e.fmt, kg: kg, ok: res.map { $0 == "ok" } ?? e.ok, step: step,
                          res: res, last: last, why: why, feel: feel)
            x.kcal = e.kcal.flatMap { (1...5000).contains($0) ? $0 : nil }
            x.resist = e.resist.map { Array($0.prefix(2).map { min(max($0, 0), 100) }) }
            x.mins = e.mins.flatMap { (1...300).contains($0) ? $0 : nil }
            x.km = e.km.flatMap { $0 > 0 && $0 <= 500 ? $0 : nil }
            return x
        }
        return LogItem(id: l.date + "-" + l.day, date: l.date, day: l.day, week: l.week, entries: entries)
    }
    private static func clean(_ w: Weigh) -> Weigh? {
        guard validDate(w.date), w.kg.isFinite, w.kg > 20, w.kg < 300 else { return nil }
        return Weigh(id: w.date, date: w.date, kg: (w.kg * 10).rounded() / 10)
    }

    /// Remplace toutes les données par une copie automatique (après confirmation)
    func restore(_ f: DataFile) {
        data = f
        if let t = f.tempo { Tempo.remplacer(t) }
        if let r = f.reglages { appliquerReglages(r) }
        data.tempo = nil
        data.reglages = nil
        save()
        applyProgram()
        RappelPlanner.reschedule(data.rappels)
        Absences.reschedule(self)
        Relances.reschedule(self)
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
        // Absences importées : dates valides seulement, au plus 500
        for a in (e.absences ?? []).prefix(500) where Store.validDate(a.start) && Store.validDate(a.end) && a.start <= a.end && ["vacances", "blessure"].contains(a.kind) {
            data.absences.removeAll { $0.id == a.id }
            data.absences.append(a)
        }
        data.absences.sort { $0.start < $1.start }
        Absences.reschedule(self)
        // Tempo importé : seulement pour les exercices pas encore appris sur ce téléphone
        if let t = e.tempo {
            var local = Tempo.echantillons()
            for (x, v) in Tempo.nettoyer(t) where local[x] == nil { local[x] = v }
            Tempo.remplacer(local)
        }
        if let r = e.reglages { appliquerReglages(r) }
        if let p = e.program, p.count == P.defaultDays.count,
           p.allSatisfy({ d in P.defaultDays.contains { $0.id == d.id } && d.plan.count <= 20 && d.plan.allSatisfy { $0.ex.allSatisfy(P.known) } }) {
            data.program = p
            applyProgram()
        }
        save()
        return logs.count
    }

    /// Réglages repris d'une copie ou d'un import : les notifications qui en dépendent sont reprogrammées (Relances refait aussi le récap du dimanche)
    func appliquerReglages(_ r: [String: Reglages.Valeur]) {
        Reglages.appliquer(r)
        Relances.reschedule(self)
    }
}
