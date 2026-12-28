import Foundation

/// Journal, absences, pesées et rappels (sorti de Store.swift en 2.10, sans changement de logique)
extension Store {
    // MARK: Journal, absences, pesées
    func saveLog(_ l: LogItem) {
        data.logs.removeAll { $0.id == l.id }
        data.logs.append(l)
        save()
    }

    func log(_ id: String) -> LogItem? { data.logs.first { $0.id == id } }

    /// Efface les données choisies. Les pesées lues dans Santé ne sont jamais effacées (elles restent dans Santé de toute façon).
    func reset(_ parts: Set<DataPart>) {
        if parts.contains(.seances) { Tempo.remplacer([:]); data.logs = []; data.ramps = [:]; data.summary = nil; data.seenLevel = 0; data.cycleWeek = nil; data.achatsGlacons = []; data.decharges = []; data.defis = [:]; data.abandon = nil }
        if parts.contains(.enCours) { data.drafts = [:]; data.coach = nil; data.abandon = nil }
        if parts.contains(.pesees) { data.weights.removeAll { $0.source != "sante" } }
        if parts.contains(.programme) { data.program = nil; data.customEx = [:]; data.uniEx = []; data.flip = false; applyProgram() }
        if parts.contains(.rappels) { data.rappels = []; RappelPlanner.reschedule([]) }
        if parts.contains(.absences) { data.absences = []; data.pauseUntil = nil; Absences.reschedule(self); Relances.reschedule(self) }
        if parts.contains(.profil) {
            data.profile = Profile(); data.skin = "acier"
            try? FileManager.default.removeItem(at: photoURL)
            try? FileManager.default.removeItem(at: photoOriginalURL)
        }
        if parts.contains(.reglages) { Reglages.effacer(); Relances.reschedule(self) }
        save()
        Rattrapage.reschedule(self)
    }

    func resetAll() { reset(Set(DataPart.allCases)) }

    /// Absence qui couvre ce jour
    func absence(on d: Date) -> Absence? {
        let k = D.string(d)
        return data.absences.first { $0.contains(k) }
    }

    func saveAbsence(_ a: Absence) {
        data.absences.removeAll { $0.id == a.id }
        data.absences.append(a)
        data.absences.sort { $0.start < $1.start }
        save()
        Absences.reschedule(self)
        Relances.reschedule(self)
    }

    func removeAbsence(_ id: String) {
        data.absences.removeAll { $0.id == id }
        save()
        Absences.reschedule(self)
        Relances.reschedule(self)
    }

    /// Fixe l'XP des séances qui n'en ont pas encore (nouvelle séance, ou anciennes séances au premier lancement)
    func sealXP() {
        guard data.logs.contains(where: { $0.xpCap == nil }) else { return }
        let per = Rewards.compute(data.logs).perLog
        for i in data.logs.indices where data.logs[i].xpCap == nil { data.logs[i].xpCap = per[data.logs[i].id] ?? 0 }
    }

    /// Séance enregistrée modifiée : historique et charges à jour ; l'XP ne peut que baisser
    func updateLog(_ l: LogItem) {
        guard !l.entries.isEmpty else { deleteLog(l.id); return }
        var l = l
        let old = log(l.id)
        if l.xpCap == nil { l.xpCap = old?.xpCap }
        for i in l.entries.indices {
            let e = l.entries[i]
            if let o = old?.entries.first(where: { $0.step == e.step && $0.ex == e.ex && $0.extra == e.extra }) {
                l.entries[i].kg0 = o.kg0 ?? o.kg
                if o.late == true { l.entries[i].late = true }
            } else if e.extra != true {
                l.entries[i].late = true
            }
        }
        saveLog(l)
    }

    /// Dernière séance enregistrée aujourd'hui pour ce jour du programme
    /// Séance de ce jour de programme encore affichée : faite aujourd'hui, ou finie depuis moins de 24 h
    func todayLog(_ day: String, now: Date = Date()) -> LogItem? {
        data.logs.filter { $0.day == day && ($0.date == D.string(now) || $0.recente(now)) }.max { ($0.start ?? .distantPast) < ($1.start ?? .distantPast) }
    }

    /// Séance prévue ce jour-là : les jours d'entraînement du programme (lun, mar, jeu, sam),
    /// remplis dans l'ordre du programme à partir de la prochaine séance. Une séance manquée décale les suivantes.
    func plannedDay(on date: String) -> Day? {
        let today = Store.today()
        guard date >= today, !P.days.isEmpty else { return nil }
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        let slots: Set<Int> = [1, 2, 4, 6]
        var idx = P.days.firstIndex { $0.id == nextDayId() } ?? 0
        var cur = D.date(today)
        // Séance déjà faite aujourd'hui : la prochaine commence demain
        if data.logs.contains(where: { $0.date == today }) { cur = cal.date(byAdding: .day, value: 1, to: cur) ?? cur }
        for _ in 0..<800 {
            let k = D.string(cur)
            if k > date { return nil }
            let wd = (cal.component(.weekday, from: cur) + 5) % 7 + 1
            // Pas de séance prévue pendant une absence : le programme reprend après
            if slots.contains(wd), !data.absences.contains(where: { $0.contains(k) }) {
                if k == date { return P.days[idx] }
                idx = (idx + 1) % P.days.count
            }
            guard let n = cal.date(byAdding: .day, value: 1, to: cur) else { return nil }
            cur = n
        }
        return nil
    }

    /// Exécute sur le fil principal (là où vivent Santé et l'interface) ; ailleurs, renvoie la valeur par défaut
    @discardableResult
    static func onMain<T: Sendable>(_ fallback: T, _ f: @MainActor () -> T) -> T {
        Thread.isMainThread ? MainActor.assumeIsolated(f) : fallback
    }

    /// Identifiant libre : « date-jour », sinon « date-jour-2 », « -3 »…
    /// Jamais celui d'une séance supprimée depuis moins de 7 jours : Santé l'efface encore, et la nouvelle partirait avec.
    func uniqueLogId(_ base: String) -> String {
        let retires = UserDefaults.standard.dictionary(forKey: Sante.cleRetraits) ?? [:]
        var id = base, n = 2
        while retires[id] != nil || data.logs.contains(where: { $0.id == id }) { id = base + "-\(n)"; n += 1 }
        return id
    }

    func deleteLog(_ id: String) {
        // L'entraînement écrit dans Santé part avec la séance, même sans horaires notés
        if let l = log(id), !Store.isUITest {
            let s = l.start, e = l.end
            Task { @MainActor in Sante.shared.deleteWorkout(logId: id, start: s, end: e) }
        }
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
        var groups: [Date: [(kg: Double, jour: Date)]] = [:]
        for w in data.weights {
            let d = D.date(w.date)
            let start = cal.dateInterval(of: .weekOfYear, for: d)?.start ?? d
            groups[start, default: []].append((w.kg, d))
        }
        return groups.map { lundi, p in
            let jours = p.map(\.jour).sorted()
            return WeekPoint(date: lundi, kg: ((p.reduce(0) { $0 + $1.kg } / Double(p.count)) * 10).rounded() / 10,
                             debut: jours.first ?? lundi, fin: jours.last ?? lundi)
        }
        .sorted { $0.date < $1.date }
    }

    /// Écart entre les deux dernières semaines pesées : « vs semaine précédente » seulement si elles se suivent,
    /// sinon la vraie date de la pesée d'avant. Dernière pesée plus ancienne que cette semaine : sa date devant.
    static func ecartPoids(_ wk: [WeekPoint], now: Date = Date(), cal: Calendar = Series.calendrier) -> String? {
        guard let l = wk.last else { return nil }
        func jour(_ d: Date) -> String { d.formatted(.dateTime.day().month(.abbreviated)) }
        var parts: [String] = []
        if Series.lundi(now, cal) != l.date {
            parts.append(l.debut == l.fin ? jour(l.fin) : (l.debut..<l.fin).formatted(.interval.day().month(.abbreviated)))
        }
        if wk.count > 1 {
            let a = wk[wk.count - 2], e = l.kg - a.kg
            let ecart = (e > 0 ? "+" : "") + nf((e * 10).rounded() / 10)
            let suit = cal.date(byAdding: .day, value: 7, to: a.date) == l.date
            parts.append(suit ? ecart + L(" kg vs semaine précédente") : String(localized: "\(ecart) kg depuis le \(jour(a.fin))"))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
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
}
