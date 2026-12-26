import Foundation
import Observation
import UIKit

/// Charges conseillées, et baisse après une longue pause
extension Store {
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

    /// Conseils utiles maintenant : étape pas commencée, exercice pas remplacé (le conseil serait celui d'un autre)
    func conseils(day: Day, week: String) -> [Advice] {
        let d = draft(day.id, week), blocks = day.blocks(week)
        return advices(day: day, week: week).filter { a in
            guard d.swap[a.ex] == nil, let i = blocks.firstIndex(where: { $0.ex.contains(a.ex) && P.fmt($0, upper: day.upper, week: week) == a.fmt }) else { return false }
            return d.res[a.key] == nil && !d.times.contains { $0.b == i && $0.w && !$0.warm }
        }
    }
}
