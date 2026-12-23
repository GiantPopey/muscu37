import Foundation
import UserNotifications

/// Séance restée ouverte : plusieurs rappels pour l'enregistrer avant 6 h.
/// Passé ce délai, elle est enregistrée et fermée telle quelle (ce qui a été noté).
enum Rattrapage {
    static let prefix = "rattrapage-"
    /// Heures après le début de la séance
    static let hours: [Double] = [4, 5, 5.75]

    static func reschedule(_ store: Store, now: Date = Date()) {
        guard !Store.isUITest else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: (0..<4).map { prefix + String($0) })
        guard let o = store.openSession(), let start = o.draft.ouverteDepuis else { return }
        let deadline = start.addingTimeInterval(Store.openWindow)
        let name = P.day(o.day).titleL
        let time = deadline.formatted(date: .omitted, time: .shortened)
        for (i, h) in hours.enumerated() {
            let fire = start.addingTimeInterval(h * 3600)
            guard fire > now else { continue }
            let last = i == hours.count - 1
            let body = last
                ? String(localized: "Ta séance \(name) sera enregistrée et fermée à \(time). Note ce qui manque avant.")
                : String(localized: "Ta séance \(name) est toujours ouverte. Enregistre-la : elle sera fermée automatiquement à \(time).")
            Notif.schedule(id: prefix + String(i), at: fire, title: String(localized: "Séance pas encore enregistrée"), body: body,
                           sound: Prefs.sound ? .default : nil, urgent: last)
        }
    }
}
