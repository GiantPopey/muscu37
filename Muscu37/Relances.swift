import Foundation
import UserNotifications

/// Messages pour faire revenir l'utilisateur après quelques jours sans séance.
enum Relances {
    struct Bank: Decodable {
        struct Msg: Decodable { var gentil: String; var taquin: String; var coach: String }
        var salutations: [String: [String]]
        var messages: [Msg]
        var presence: [String: [String]]?
    }

    /// « Tu es toujours là ? » dans le ton choisi
    static func presence(seed: Int) -> String {
        let list = bank?.presence?[tone] ?? bank?.presence?["taquin"] ?? []
        guard !list.isEmpty else { return String(localized: "Tu es toujours là ?") }
        return list[abs(seed) % list.count]
    }

    static let idPrefix = "relance-"
    static let tones = [("gentil", String(localized: "Gentil")), ("taquin", String(localized: "Taquin")), ("coach", String(localized: "Coach sévère"))]

    static let bank: Bank? = {
        guard let u = Bundle.main.url(forResource: "Relances", withExtension: "json"),
              let d = try? Data(contentsOf: u) else { return nil }
        return try? JSONDecoder().decode(Bank.self, from: d)
    }()

    static var enabled: Bool { UserDefaults.standard.object(forKey: "relOn") as? Bool ?? true }
    static var tone: String { UserDefaults.standard.string(forKey: "relTone") ?? "taquin" }
    static var firstAfter: Int { min(max(UserDefaults.standard.object(forKey: "relDays") as? Int ?? 3, 2), 7) }
    static var usesName: Bool { UserDefaults.standard.object(forKey: "relName") as? Bool ?? true }

    /// Un message : une salutation du ton choisi, puis la phrase d'accroche
    static func message(tone: String, name: String, seance: String, seed: Int) -> String? {
        guard let b = bank, !b.messages.isEmpty else { return nil }
        var greet = (b.salutations[tone] ?? b.salutations["taquin"] ?? [""])
        if name.isEmpty || !usesName { greet = greet.filter { !$0.contains("{prenom}") } }
        let g = greet.isEmpty ? "" : greet[abs(seed) % greet.count].replacingOccurrences(of: "{prenom}", with: name)
        let m = b.messages[abs(seed / 7 + seed * 13) % b.messages.count]
        let text = tone == "gentil" ? m.gentil : (tone == "coach" ? m.coach : m.taquin)
        let body = text.replacingOccurrences(of: "{seance}", with: seance)
        return g.isEmpty ? body : g + " " + body
    }

    /// Recalcule les relances : la première après N jours sans séance, puis une tous les 2 jours (8 au plus).
    static func reschedule(_ store: Store, now: Date = Date()) {
        RappelSerie.reschedule(store, now: now)
        RecapDimanche.reschedule(store, now: now)
        let center = UNUserNotificationCenter.current()
        // Une absence terminée compte comme une reprise : les relances repartent de sa fin
        let lastDay = (store.data.logs.map(\.date) + store.data.absences.map(\.end).filter { $0 <= D.string(now) }).max().map(D.date) ?? now
        let pause = store.data.pauseUntil
        let absences = store.data.absences
        let name = store.data.profile.name
        let seance = P.day(store.nextDayId()).titleL
        let tone = self.tone
        center.getPendingNotificationRequests { pending in
            center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(idPrefix) })
            guard enabled else { return }
            let cal = Calendar.current
            for i in 0..<8 {
                guard let day = cal.date(byAdding: .day, value: firstAfter + 2 * i, to: cal.startOfDay(for: lastDay)),
                      let fire = cal.date(bySettingHour: 18, minute: 7, second: 0, of: day), fire > now else { continue }
                if let p = pause, fire < p { continue }
                if absences.contains(where: { $0.contains(D.string(fire)) }) { continue }
                let seed = Int(fire.timeIntervalSince1970 / 3600)
                guard let text = message(tone: tone, name: name, seance: seance, seed: seed) else { return }
                let c = UNMutableNotificationContent()
                c.title = "Muscu 3/7"
                c.body = text
                c.sound = Prefs.sound ? .default : nil
                let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                center.add(UNNotificationRequest(identifier: idPrefix + String(i), content: c,
                                                 trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
            }
        }
    }

}
