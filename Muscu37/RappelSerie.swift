import Foundation
import UserNotifications

/// Bouton de notification à suivre une fois l'app ouverte
enum Ouverture { case glacon, seance }

/// Rappels de la flamme : la veille de l'échéance (19 h) et le jour même (12 h).
enum RappelSerie {
    static let prefix = "serie-"

    /// Moments des rappels pour l'état donné (testable sans notifications)
    static func moments(_ s: Serie, now: Date, cal: Calendar = Series.calendrier) -> [(String, Date)] {
        // Flamme éteinte : l'échéance pour l'allumer est affichée, sans rappel
        guard let e = s.echeance, s.etat != .eteinte, s.etat != .braise else { return [] }
        var out: [(String, Date)] = []
        if let veille = cal.date(byAdding: .day, value: -1, to: e), let t = cal.date(bySettingHour: 19, minute: 3, second: 0, of: veille), t > now {
            out.append(("veille", t))
        }
        if let t = cal.date(bySettingHour: 12, minute: 3, second: 0, of: e), t > now { out.append(("jour", t)) }
        return out
    }

    /// Texte dans le ton choisi : la flamme s'éteint (avec ou sans assez d'XP pour un glaçon), est protégée, ou va seulement baisser
    static func texte(_ s: Serie, _ id: String, tone: String, achat: Bool) -> (titre: String, corps: String, boutons: Bool) {
        let soir = id == "jour"
        // Elle a encore un filet (rattrapage) : rien ne s'éteint ce soir-là
        guard s.etat == .faible || s.etat == .glace || s.sansFilet else {
            let quoi = s.manque >= 2 ? L("2 séances") : L("une séance")
            return (L("Ta flamme"), soir ? String(localized: "Dernier jour pour garder ta flamme de \(s.jours) jours : \(quoi) avant minuit.")
                    : String(localized: "Ta flamme de \(s.jours) jours : \(quoi) d'ici demain soir pour la garder."), false)
        }
        // Un seul glaçon par arrêt : déjà glacée, il n'en sert pas un autre
        if s.glacons > 0, s.etat != .glace {
            return (L("Ta flamme est protégée"), tone == "gentil" ? L("Pas de souci : ton glaçon protège ta flamme si tu te reposes ce soir.")
                    : tone == "coach" ? L("Glaçon prêt : flamme protégée 5 jours. Reviens avant.") : L("Tu as un glaçon. Ta flamme respire… mais elle te juge un peu."), false)
        }
        let titre = soir ? L("Ta flamme s'éteint ce soir") : L("Ta flamme s'éteint demain soir")
        // Il manque 2 séances, et une seule compte par jour : promettre qu'une seule suffit serait faux
        if s.manque >= 2, s.etat != .glace, s.etat != .faible {
            if !soir { return (titre, L("Il manque 2 séances : une ce soir, une demain."), achat) }
            return achat ? (titre, L("Il manque 2 séances et une seule compte par jour. Un glaçon peut encore la garder."), true)
                         : (titre, L("Une séance aujourd'hui, une autre cette semaine, et elle se rallume."), false)
        }
        if achat, s.etat != .glace {
            return (titre, tone == "gentil" ? String(localized: "Une petite séance, ou un glaçon pour protéger tes \(s.jours) jours ?")
                    : tone == "coach" ? String(localized: "Flamme en danger. Séance maintenant, ou glaçon : \(Series.prixGlacon) XP.")
                    : String(localized: "\(s.jours) jours, et tu la laisserais mourir de froid ? Séance ou glaçon, choisis vite."), true)
        }
        return (titre, tone == "gentil" ? L("Ta flamme compte sur toi : une séance à temps et elle reste allumée.")
                : tone == "coach" ? (soir ? String(localized: "Une séance avant minuit. C'est la seule façon de garder tes \(s.jours) jours.")
                                    : String(localized: "Une séance d'ici demain minuit. C'est la seule façon de garder tes \(s.jours) jours."))
                : L("Plus de glaçon, plus d'excuse. Ta flamme t'attend."), false)
    }

    static var actions: UNNotificationCategory {
        UNNotificationCategory(identifier: "flamme", actions: [
            UNNotificationAction(identifier: "demarrer", title: L("Démarrer"), options: [.foreground]),
            UNNotificationAction(identifier: "glacon", title: L("Prendre un glaçon"), options: [.foreground], icon: UNNotificationActionIcon(systemImageName: "snowflake"))
        ], intentIdentifiers: [], options: [])
    }

    static func reschedule(_ store: Store, now: Date = Date()) {
        guard !Store.isUITest else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [prefix + "samedi", prefix + "mardi", prefix + "veille", prefix + "jour"])
        let s = store.serieReelle, achat = store.peutAcheterGlacon(nil, s)
        for (id, t) in moments(s, now: now) {
            let m = texte(s, id, tone: Relances.tone, achat: achat)
            Notif.schedule(id: prefix + id, at: t, title: m.titre, body: m.corps, sound: Prefs.sound ? .default : nil, urgent: false,
                           category: m.boutons ? "flamme" : nil)
        }
    }
}
