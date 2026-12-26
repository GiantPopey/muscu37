import Foundation

/// Minutes de vélo, même quand l'app a été fermée ou oubliée pendant qu'il tournait
extension Store {
    /// Minutes de vélo vraiment pédalées dans l'étape
    static func minutesVelo(_ marks: [TimeMark], block: Int, now: Date = Date()) -> Int {
        Int((marks.filter { $0.b == block && !$0.warm }.reduce(0.0) { $0 + max(0, ($1.e ?? now).timeIntervalSince($1.s)) } / 60).rounded())
    }

    /// Vélo arrêté avec la séance : ses minutes sont gardées (il n'a pas de séries)
    static func veloEnPartie(_ marks: [TimeMark], block: Int) -> ExRes? {
        let m = minutesVelo(marks, block: block)
        guard m > 0 else { return nil }
        var r = ExRes(state: "part")
        r.mins = m
        return r
    }

    /// Vélo laissé ouvert : il s'arrête à la fin prévue du minuteur, ou au début de la pause, jamais au moment du retour
    func fermerVelo(_ d: Draft, day: Day, week: String, date: String? = nil, now: Date = Date()) -> Draft {
        var d = d
        let blocks = day.blocks(week, on: date ?? draftDate(day.id, week))
        guard let i = d.times.lastIndex(where: { $0.e == nil && !$0.warm }), d.times[i].b < blocks.count, blocks[d.times[i].b].kind == .cardio else { return d }
        let m = d.times[i], b = blocks[m.b], st = P.steps(b, fmt: P.fmt(b, upper: day.upper, week: week))
        let prevu = m.i.flatMap { st.indices.contains($0) ? Double(st[$0].secs) : nil } ?? P.minutes(b) * 60
        var fin = m.s.addingTimeInterval(prevu)
        if let c = data.coach, c.day == day.id, c.week == week, c.block == m.b {
            // Même minuteur déjà compté avant une première fermeture de l'app
            let deja = d.times.filter { $0.b == m.b && $0.i == m.i && !$0.warm }.reduce(0.0) { $0 + max(0, ($1.e ?? $1.s).timeIntervalSince($1.s)) }
            if let reste = c.paused { fin = m.s.addingTimeInterval(max(0, prevu - reste - deja)) } else if let e = c.end { fin = e }
        }
        d.times[i].e = max(m.s, min(fin, now))
        return d
    }
}
