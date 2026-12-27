import Foundation
import Observation
import UIKit

/// File des séances, brouillon du jour, abandon et restauration
extension Store {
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

    /// Une séance ne reste pas ouverte plus de 6 h : passé ce délai, elle est enregistrée et fermée
    static let openWindow: TimeInterval = 6 * 3600

    /// Clé du brouillon : la séance ouverte de ce jour de programme (commencée il y a moins de 24 h), sinon celle d'aujourd'hui
    func draftKey(_ day: String, _ week: String) -> String {
        let k = Store.today() + day + week
        if data.drafts[k] != nil { return k }
        return data.drafts.first { $0.key.count == 10 + day.count + week.count && $0.key.hasSuffix(day + week) && $0.value.isOpen() }?.key ?? k
    }
    /// Date (jour de début) de la séance en cours pour ce jour de programme
    func draftDate(_ day: String, _ week: String) -> String { String(draftKey(day, week).prefix(10)) }
    /// Brouillon à garder : celui d'aujourd'hui ou une séance encore ouverte
    func isLive(_ k: String, _ d: Draft) -> Bool { d.startedAt == nil ? k.hasPrefix(Store.today()) : d.isOpen() }

    func draft(_ day: String, _ week: String) -> Draft { data.drafts[draftKey(day, week)] ?? Draft() }

    func setDraft(_ d: Draft, _ day: String, _ week: String, now: Date = Date()) {
        var d = d
        // Un repos ou un vélo en cours n'est pas de l'inactivité, même long
        let jusque = data.coach.flatMap { $0.day == day && $0.week == week ? $0.end : nil }
        if let avant = data.drafts[draftKey(day, week)] { d.deduire(depuis: avant, jusque: jusque, now: now) }
        d.touche = now
        if data.drafts.contains(where: { !isLive($0.key, $0.value) }) { closeStaleDrafts(save: false) }
        data.drafts[draftKey(day, week)] = d
        save()
        Rattrapage.reschedule(self)
    }

    /// Une séance ouverte depuis plus de 6 h est enregistrée telle quelle (ce qui a été noté),
    /// puis son résumé est montré une fois.
    func closeStaleDrafts(save doSave: Bool = true) {
        if let a = data.abandon, !a.valable() { data.abandon = nil }
        for (k, d) in data.drafts where !isLive(k, d) && k.count > 11 {
            let date = String(k.prefix(10))
            let rest = String(k.dropFirst(10))
            let day = String(rest.dropLast()), wk = String(rest.suffix(1))
            guard Store.validDate(date), P.defaultDays.contains(where: { $0.id == day }), ["A", "B"].contains(wk) else { continue }
            var log = buildLog(day: P.day(day), week: wk, fermerVelo(d.rendue, day: P.day(day), week: wk, date: date), date: date, live: false)
            // Sa place dans le coach part avec elle : sinon l'accueil propose de reprendre une séance déjà enregistrée
            if data.coach?.day == day, data.coach?.week == wk { data.coach = nil }
            guard !log.entries.isEmpty else { continue }
            log.id = uniqueLogId(log.id)
            log.auto = true
            // Séance fermée au bout de 6 h : l'entraînement s'arrête à la dernière action notée
            let title = "\(P.day(day).nameL) · \(P.day(day).titleL)", end = log.end ?? Date(), id = log.id
            let bikes = Sante.pauses(log)
            let fmts = log.entries.map(\.fmt), kg = latestKg
            if Store.onMain(false, { Sante.shared.stopLive(save: true, title: title, logId: id, at: end, bikes: bikes, fmts: fmts, kg: kg) }) { log.live = true }
            data.logs.append(log)
            data.summary = log.id
            advanceCycle(after: log)
        }
        data.drafts = data.drafts.filter { isLive($0.key, $0.value) }
        if let c = data.coach, c.date != Store.today(), !draft(c.day, c.week).isOpen() { data.coach = nil }
        if doSave { save() }
        Rattrapage.reschedule(self)
    }

    func advanceCycle(after log: LogItem) {
        guard log.day == P.days.last?.id else { return }
        data.cycleWeek = log.week == "A" ? "B" : "A"
    }

    /// Termine la séance : enregistre ce qui est fait (séries en cours comprises)
    @discardableResult
    func finishSession(day: Day, week: String) -> LogItem? {
        var d = fermerVelo(draft(day.id, week).rendue, day: day, week: week)
        d.deduire(depuis: d, jusque: nil)
        var log = buildLog(day: day, week: week, d, date: draftDate(day.id, week))
        guard !log.entries.isEmpty else {
            Store.onMain(false) { Sante.shared.stopLive(save: false) }
            return nil
        }
        // Deuxième séance du même jour : gardée à côté de la première, jamais à sa place
        log.id = uniqueLogId(log.id)
        // Entraînement en direct : arrêté et écrit dans Santé avec l'identifiant de la séance (la fin de séance ne l'écrit pas une 2e fois)
        let title = "\(day.nameL) · \(day.titleL)", end = log.end ?? Date(), id = log.id
        let bikes = Sante.pauses(log)
        let fmts = log.entries.map(\.fmt), kg = latestKg
            if Store.onMain(false, { Sante.shared.stopLive(save: true, title: title, logId: id, at: end, bikes: bikes, fmts: fmts, kg: kg) }) { log.live = true }
        data.logs.append(log)
        advanceCycle(after: log)
        if data.coach?.day == day.id { data.coach = nil }
        clearDraft(day.id, week)
        return log
    }

    /// Abandonne la séance : rien n'est enregistré ; s'il y avait quelque chose de fait, elle reste restaurable 24 h
    func abandonSession(day: String, week: String, coach: CoachSave? = nil, now: Date = Date()) {
        let cle = draftKey(day, week)
        if let d = data.drafts[cle], !d.res.isEmpty || d.doneSets > 0 {
            data.abandon = Abandon(date: now, day: day, week: week, cle: cle, draft: d, coach: coach)
        }
        data.coach = nil
        clearDraft(day, week)
        Store.onMain(false) { Sante.shared.stopLive(save: false) }
    }

    /// Remet la séance abandonnée comme elle était ; elle redevient la séance en cours
    @discardableResult
    func restaurerSeance(now: Date = Date()) -> String? {
        guard let a = data.abandon, a.valable(now) else { return nil }
        var d = a.draft
        d.deduire(depuis: a.draft, jusque: nil, now: now)
        d.touche = now
        d.reouverte = now
        data.drafts = data.drafts.filter { $0.key.dropFirst(10) != a.cle.dropFirst(10) }
        data.drafts[a.cle] = d
        data.coach = a.coach
        data.coach?.end = nil
        data.coach?.paused = nil
        data.abandon = nil
        save()
        Rattrapage.reschedule(self)
        return a.day
    }

    /// Étape retirée ou ajoutée pendant la séance : les séries et les XP déjà notés suivent leur étape
    func renumeroter(_ day: String, _ week: String, _ place: (Int) -> Int?) {
        let k = draftKey(day, week)
        if var d = data.drafts[k] {
            d.times = d.times.compactMap { m in place(m.b).map { var n = m; n.b = $0; return n } }
            d.rewarded = d.rewarded.compactMap(place)
            d.gardees = d.gardees.compactMap(place)
            d.declared = d.declared.compactMap(place)
            if let a = d.avant { if let n = place(a.block) { d.avant?.block = n } else { d.avant = nil } }
            data.drafts[k] = d
        }
        if let c = data.coach, c.free == nil, c.day == day, c.week == week {
            if let n = place(c.block) { data.coach?.block = n } else { data.coach = nil }
        }
    }

    /// Séance affichée à l'ouverture : celle en cours, sinon celle finie depuis moins de 24 h, sinon la suivante
    func jourAffiche(_ now: Date = Date()) -> String {
        openSession()?.day ?? doneLogs.filter { $0.recente(now) }.max { ($0.end ?? .distantPast) < ($1.end ?? .distantPast) }?.day ?? nextDayId()
    }

    func clearDraft(_ day: String, _ week: String) {
        data.drafts.removeValue(forKey: draftKey(day, week))
        save()
        Rattrapage.reschedule(self)
    }

    /// Séance commencée aujourd'hui et pas encore enregistrée (pour proposer de la reprendre)
    func openSession() -> (day: String, week: String, draft: Draft)? {
        if let c = data.coach, c.free == nil, c.date == Store.today() || draft(c.day, c.week).isOpen() { return (c.day, c.week, draft(c.day, c.week)) }
        for (k, d) in data.drafts.sorted(by: { $0.key > $1.key }) where isLive(k, d) && d.started != nil && (!d.res.isEmpty || d.doneSets > 0) {
            let date = String(k.prefix(10)), rest = String(k.dropFirst(10))
            guard rest.count > 1 else { continue }
            let day = String(rest.dropLast()), wk = String(rest.suffix(1))
            // Brouillon déjà enregistré (séance commencée avant la séance enregistrée) : rien d'ouvert
            if d.reouverte == nil, data.logs.contains(where: { $0.date == date && $0.day == day && ($0.start ?? .distantPast) >= (d.started ?? .distantFuture) }) { continue }
            return (day, wk, d)
        }
        return nil
    }
}
