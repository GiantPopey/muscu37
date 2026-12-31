import Foundation
import UserNotifications

enum RappelKind: String, Codable, CaseIterable, Identifiable {
    case seance, pesee
    var id: String { rawValue }
    var label: String { self == .seance ? L("Séance") : L("Pesée") }
    var icon: String { self == .seance ? "dumbbell.fill" : "scalemass.fill" }
}

/// Un rappel : jours de la semaine (1 = lundi … 7 = dimanche), heure,
/// fréquence en semaines, date de début et date de fin facultative.
struct Rappel: Codable, Identifiable, Hashable {
    var id: String = UUID().uuidString
    var kind: RappelKind
    var days: [Int]
    var hour: Int
    var minute: Int
    var everyWeeks: Int = 1
    var start: Date = Calendar.current.startOfDay(for: Date())
    var end: Date? = nil
    var on: Bool = true

    static func preset(_ k: RappelKind) -> Rappel {
        k == .seance
            ? Rappel(kind: .seance, days: [1, 2, 4, 6], hour: 18, minute: 0)
            : Rappel(kind: .pesee, days: [1, 3, 5, 7], hour: 7, minute: 0)
    }

    /// Valeurs bornées, pour qu'un fichier modifié à la main ne casse rien.
    var sanitized: Rappel {
        var r = self
        r.days = Array(Set(days.filter { (1...7).contains($0) })).sorted()
        r.hour = min(max(hour, 0), 23)
        r.minute = min(max(minute, 0), 59)
        r.everyWeeks = min(max(everyWeeks, 1), 4)
        if let e = end, e < start { r.end = start }
        return r
    }
}

enum RappelPlanner {
    static let idPrefix = "rappel-"
    /// iOS garde au plus 64 notifications en attente : on en laisse pour le coach et le minuteur.
    static let budget = 48
    static var dayLetters: [String] { let w = Calendar.current.veryShortWeekdaySymbols; return Array(w[1...]) + [w[0]] }
    static var dayNames: [String] { let w = Calendar.current.weekdaySymbols; return Array(w[1...]) + [w[0]] }

    static var calendar: Calendar {
        var c = Calendar(identifier: .iso8601)
        c.timeZone = .current
        c.locale = .current
        return c
    }

    /// 1 = lundi … 7 = dimanche
    static func isoWeekday(_ d: Date, _ cal: Calendar) -> Int {
        (cal.component(.weekday, from: d) + 5) % 7 + 1
    }

    static func occurrences(_ raw: Rappel, after now: Date, limit: Int, horizonDays: Int = 120) -> [Date] {
        let r = raw.sanitized
        guard r.on, !r.days.isEmpty, limit > 0 else { return [] }
        let cal = calendar
        let today = cal.startOfDay(for: now)
        guard let anchor = cal.dateInterval(of: .weekOfYear, for: r.start)?.start else { return [] }
        let firstDay = max(today, cal.startOfDay(for: r.start))
        let lastDay = r.end.map { cal.startOfDay(for: $0) }
        var out: [Date] = []
        for offset in 0..<horizonDays {
            guard let day = cal.date(byAdding: .day, value: offset, to: firstDay) else { break }
            if let l = lastDay, day > l { break }
            guard r.days.contains(isoWeekday(day, cal)),
                  let ws = cal.dateInterval(of: .weekOfYear, for: day)?.start else { continue }
            let weeks = (cal.dateComponents([.day], from: anchor, to: ws).day ?? 0) / 7
            guard weeks >= 0, weeks % r.everyWeeks == 0,
                  let fire = cal.date(bySettingHour: r.hour, minute: r.minute, second: 0, of: day),
                  fire > now else { continue }
            out.append(fire)
            if out.count >= limit { break }
        }
        return out
    }

    /// « lun., jeu., sam. à 17:30 » ; la fréquence et les dates seulement si elles changent quelque chose
    static func summary(_ r: Rappel) -> String {
        let s = r.sanitized, courts = Calendar.current.shortWeekdaySymbols
        let jours = s.days.count == 7 ? L("Tous les jours") : s.days.count == 1 ? String(localized: "Chaque \(dayNames[s.days[0] - 1])")
            : s.days.map { courts[$0 % 7] }.joined(separator: ", ")
        let heure = (Calendar.current.date(bySettingHour: s.hour, minute: s.minute, second: 0, of: Date()) ?? Date()).formatted(date: .omitted, time: .shortened)
        let freq = s.everyWeeks == 1 ? "" : ", " + String(localized: "toutes les \(s.everyWeeks) semaines")
        let debut = Calendar.current.startOfDay(for: s.start) > Calendar.current.startOfDay(for: Date())
            ? L(" · dès le ") + s.start.formatted(.dateTime.day().month(.abbreviated)) : ""
        let fin = s.end.map { L(" · jusqu'au ") + $0.formatted(.dateTime.day().month(.abbreviated).year()) } ?? ""
        return String(localized: "\(jours) à \(heure)") + freq + debut + fin
    }

    static func content(_ r: Rappel, at date: Date) -> UNMutableNotificationContent {
        let c = UNMutableNotificationContent()
        if r.kind == .seance {
            c.title = L("C'est l'heure de ta séance")
            let wd = isoWeekday(date, calendar)
            let ids = [1: "lun", 2: "mar", 4: "jeu", 6: "sam"]
            if let id = ids[wd] {
                let d = P.day(id)
                c.body = String(localized: "\(d.nameL) : \(d.titleL). Ouvre l'app pour lancer le coach.")
            } else {
                c.body = L("Ouvre l'app pour choisir ta séance.")
            }
        } else {
            c.title = L("Pesée du matin")
            c.body = L("À jeun, avant de manger. Note-la dans Progrès.")
        }
        c.sound = Prefs.sound ? .default : nil
        return c
    }

    /// Recalcule toutes les notifications de rappel (à l'ouverture et après chaque modification).
    static func reschedule(_ rappels: [Rappel], now: Date = Date()) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            let old = pending.map(\.identifier).filter { $0.hasPrefix(idPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: old)
            var all: [(Rappel, Date)] = []
            for r in rappels {
                for d in occurrences(r, after: now, limit: budget) { all.append((r, d)) }
            }
            all.sort { $0.1 < $1.1 }
            let cal = calendar
            for (r, d) in all.prefix(budget) {
                let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: d)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                let id = idPrefix + r.id + "-" + String(Int(d.timeIntervalSince1970))
                center.add(UNNotificationRequest(identifier: id, content: content(r, at: d), trigger: trigger))
            }
        }
    }
}
