import Foundation
import UserNotifications

/// Séance restée ouverte : rappels pour la noter avant 24 h sans action.
/// Passé ce délai, elle est enregistrée telle quelle : les étapes non notées (et leurs XP) sont perdues.
enum Rattrapage {
    static let prefix = "rattrapage-"
    /// Heures après la dernière action dans la séance
    static let hours: [Double] = [1, 6, 18, 23]

    static func reschedule(_ store: Store, now: Date = Date()) {
        guard !Store.isUITest else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: hours.indices.map { prefix + String($0) })
        guard let o = store.openSession(), let last = o.draft.lastActivity else { return }
        let deadline = last.addingTimeInterval(Store.openWindow)
        let name = P.day(o.day).titleL
        let time = deadline.formatted(date: .omitted, time: .shortened)
        for (i, h) in hours.enumerated() {
            let fire = last.addingTimeInterval(h * 3600)
            guard fire > now else { continue }
            let when = Calendar.current.isDate(deadline, inSameDayAs: fire) ? time : String(localized: "demain \(time)")
            let body = i == hours.count - 1
                ? String(localized: "Dernière heure : enregistre ta séance \(name) avant \(when). Sinon, les étapes non notées et leurs XP seront perdues.")
                : String(localized: "Ta séance \(name) n'est pas enregistrée. Note ce que tu as fait avant \(when) : après, les étapes non notées et leurs XP seront perdues.")
            Notif.schedule(id: prefix + String(i), at: fire, title: String(localized: "Séance non enregistrée"), body: body,
                           sound: Prefs.sound ? .default : nil, urgent: i == hours.count - 1)
        }
    }
}
