import Foundation
import UserNotifications

/// Récap du dimanche soir (19 h) : séances faites sur prévues (une par jour du programme et par semaine), minutes de cardio, série et records de la semaine.
/// Le texte est recalculé à chaque passage dans l'app et après chaque séance (Relances.reschedule).
enum RecapDimanche {
    static let id = "recap-dimanche"
    static var enabled: Bool { UserDefaults.standard.object(forKey: "recapDimanche") as? Bool ?? true }

    /// Prochain dimanche 19 h après `now`
    static func next(_ now: Date, cal: Calendar = Series.calendrier) -> Date? {
        cal.nextDate(after: now, matching: DateComponents(hour: 19, minute: 0, weekday: 1), matchingPolicy: .nextTime)
    }

    /// Texte du récap pour la semaine de `day` (testable sans notification)
    static func body(logs: [LogItem], prevues: Int, serie: Int, day: Date, cal: Calendar = Series.calendrier) -> String {
        let k = Series.cle(day, cal)
        let lundi = Series.lundi(day, cal)
        let done = logs.filter { Series.cle(D.date($0.date), cal) == k }.count
        let c = Series.cardioApp(logs, now: day, cal: cal)
        let before = logs.filter { D.date($0.date) < lundi }
        let records = Rewards.compute(logs).records - Rewards.compute(before).records
        var parts = [String(localized: "\(done)/\(max(done, prevues)) séances")]
        if c.tranquille + c.fractionne > 0 { parts.append(String(localized: "\(Int(c.tranquille + c.fractionne)) min de cardio")) }
        if serie > 0 { parts.append(serie > 1 ? String(localized: "série de \(serie) semaines") : L("série de 1 semaine")) }
        if records > 0 { parts.append(records > 1 ? String(localized: "\(records) records") : L("1 record")) }
        return parts.joined(separator: " · ")
    }

    static func reschedule(_ store: Store, now: Date = Date()) {
        guard !Store.isUITest else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
        guard enabled, let fire = next(now) else { return }
        let text = body(logs: store.data.logs, prevues: P.days.count, serie: store.serie.semaines, day: fire)
        Notif.schedule(id: id, at: fire, title: L("Ta semaine"), body: text, sound: Prefs.sound ? .default : nil, urgent: false)
    }
}
