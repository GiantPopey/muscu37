import Foundation
import UserNotifications

/// Série de semaines : 2 séances valides gardent la série, 3 donnent un bonus d'XP, 4 un plus gros bonus.
/// Une semaine manquée est sauvée par un glaçon (gagné ou acheté), par une semaine de décharge acceptée,
/// par une absence (vacances, blessure), ou rattrapée par une séance le lundi ou le mardi suivant.
/// Tout est recalculé depuis l'historique ; seuls les achats de glaçons et les décharges acceptées sont stockés.
struct Serie: Equatable {
    enum Etat: String { case normale, halo, faible, glace, braise, eteinte }
    /// Bilan d'une semaine terminée
    enum Semaine: String { case tenue, glace, protegee, rattrapee, manquee }
    struct Bilan: Equatable { var lundi: String; var bilan: Semaine; var seances: Int }

    /// Semaines d'affilée affichées (la semaine en cours compte dès qu'elle a 2 séances)
    var semaines = 0
    /// Meilleure série atteinte
    var record = 0
    /// Séances valides cette semaine
    var cetteSemaine = 0
    /// Glaçons en réserve (2 au plus)
    var glacons = 0
    var etat: Etat = .eteinte
    /// Série cassée mais rattrapable : une séance avant cette date la rallume
    var rattrapageAvant: Date? = nil
    /// Semaine de décharge proposée (lundi de la semaine, « aaaa-mm-jj ») et pas encore acceptée
    var dechargeProposee: String? = nil
    /// Cette semaine est une semaine de décharge acceptée
    var enDecharge = false
    /// Semaines terminées, de la plus ancienne à la plus récente
    var historique: [Bilan] = []

    /// Palier de la flamme (0 = orange … 16 = cinq couleurs, 17 = légendaire) et taille (0 petite … 2 grande)
    var palier: Int { semaines >= 52 ? 17 : max(0, (semaines - 1) / 3) }
    var taille: Int { semaines >= 52 ? 2 : max(0, (semaines - 1) % 3) }
    var flamme: FlammeEtat {
        switch etat {
        case .normale: return .normale
        case .halo: return .halo
        case .faible: return .faible
        case .glace: return .glace
        case .braise: return .braise
        case .eteinte: return .eteinte
        }
    }
}

enum Series {
    static let minSemaine = 2
    static let bonus3 = 100
    static let bonus4 = 250
    static let plafondSemaine = 1000
    static let prixGlacon = 300
    static let maxGlacons = 2
    /// Une semaine de décharge proposée toutes les 12 semaines de série
    static let rythmeDecharge = 12

    static var calendrier: Calendar {
        var c = Calendar(identifier: .iso8601)
        c.timeZone = .current
        return c
    }

    /// Lundi de la semaine d'une date « aaaa-mm-jj »
    static func lundi(_ d: Date, _ cal: Calendar = calendrier) -> Date {
        cal.dateInterval(of: .weekOfYear, for: d)?.start ?? cal.startOfDay(for: d)
    }
    static func cle(_ d: Date, _ cal: Calendar = calendrier) -> String { D.string(lundi(d, cal)) }

    /// Étapes prévues pour une séance (programme du jour), au moins celles qui ont été notées
    static func prevues(_ l: LogItem) -> Int {
        let notees = Set(l.entries.filter { $0.extra != true }.compactMap(\.step)).count
        let plan = P.days.first { $0.id == l.day }?.blocks(l.week, on: l.date).count ?? 0
        return max(notees, plan)
    }

    /// Séance valide : au moins la moitié des étapes faites (une étape validée trop vite ne compte pas).
    /// `cardioCompte` faux (avant le rang Régulier) : l'étape cardio est un bonus, elle ne compte ni dans les étapes
    /// prévues ni dans les étapes faites.
    static func valide(_ l: LogItem, prevues: (LogItem) -> Int = Series.prevues, cardioCompte: Bool = true) -> Bool {
        let utiles = l.entries.filter { $0.extra != true && (cardioCompte || !P.cardioEx.contains($0.ex)) }
        let faites = Set(utiles.filter { $0.fast != true && $0.result != "skip" }.compactMap(\.step)).count
        guard faites > 0 else { return false }
        let cardio = cardioCompte ? 0 : max(Set(l.entries.filter { P.cardioEx.contains($0.ex) }.compactMap(\.step)).count,
                                            P.days.first { $0.id == l.day }?.blocks(l.week, on: l.date).filter { $0.kind == .cardio }.count ?? 0)
        return faites * 2 >= prevues(l) - cardio
    }

    /// Séances faites une fois le rang Régulier atteint (XP des étapes et des records, plafond de la semaine compris) :
    /// à partir de là, l'étape cardio compte pour valider la séance
    static func apresRegulier(_ logs: [LogItem], prevues: (LogItem) -> Int = Series.prevues, cal: Calendar = calendrier) -> Set<String> {
        // Rang 3 : Régulier
        guard let r = Ranks.list.first(where: { $0.id == 3 }) else { return [] }
        let seuil = Rewards.xpAt(level: r.from)
        let per = Rewards.compute(logs, prevues: prevues, bonus: false).perLog
        func quand(_ l: LogItem) -> Date { l.start ?? D.date(l.date) }
        var parSemaine: [String: Int] = [:], total = 0, out: Set<String> = []
        for l in logs.sorted(by: { (quand($0), $0.id) < (quand($1), $1.id) }) {
            if total >= seuil { out.insert(l.id) }
            let k = cle(D.date(l.date), cal), avant = parSemaine[k] ?? 0
            parSemaine[k] = avant + (per[l.id] ?? 0)
            total += min(plafondSemaine, parSemaine[k]!) - min(plafondSemaine, avant)
        }
        return out
    }

    /// Minutes de cardio faites dans l'app depuis lundi : à allure tranquille, et en fractionné (comptées double, règle de l'OMS)
    static func cardioApp(_ logs: [LogItem], now: Date = Date(), cal: Calendar = calendrier) -> (tranquille: Double, fractionne: Double) {
        let k = cle(now, cal)
        var t = 0.0, f = 0.0
        for l in logs where cle(D.date(l.date), cal) == k {
            for e in l.entries {
                let m = minutes(e, in: l)
                if e.fmt == "cardioF" { f += m } else { t += m }
            }
        }
        return (t, f)
    }

    /// Durée de l'étape de cardio au programme de ce jour-là (20 min si on ne la retrouve pas)
    static func planned(_ e: Entry, in l: LogItem) -> Double {
        let b = P.days.first { $0.id == l.day }?.blocks(l.week, on: l.date).first { $0.kind == .cardio && $0.fractionne == (e.fmt == "cardioF") }
        return b.map(P.minutes) ?? 20
    }

    /// Minutes de cardio qui comptent : celles notées à la main, sinon la durée prévue si l'étape n'a pas été validée trop vite (moitié si en partie)
    static func minutes(_ e: Entry, in l: LogItem) -> Double {
        guard P.cardioEx.contains(e.ex), e.result != "skip", e.extra != true else { return 0 }
        if let m = e.mins { return Double(m) }
        guard e.fast != true else { return 0 }
        return e.result == "ok" ? planned(e, in: l) : planned(e, in: l) / 2
    }

    /// Vélos de la semaine validés trop vite, sans minutes notées : ils ne comptent pas
    static func cardioIgnored(_ logs: [LogItem], now: Date = Date(), cal: Calendar = calendrier) -> Int {
        let k = cle(now, cal)
        return logs.filter { cle(D.date($0.date), cal) == k }.flatMap { l in
            l.entries.filter { P.cardioEx.contains($0.ex) && $0.result != "skip" && $0.extra != true && minutes($0, in: l) == 0 }
        }.count
    }

    /// Séances valides par semaine (clé = lundi). Comme pour l'XP, au plus 2 séances comptent sur 24 h glissantes.
    static func parSemaine(_ logs: [LogItem], prevues: (LogItem) -> Int = Series.prevues, cal: Calendar = calendrier) -> [String: [Date]] {
        var out: [String: [Date]] = [:]
        var comptees: [Date] = []
        func quand(_ l: LogItem) -> Date { l.start ?? D.date(l.date) }
        let regulier = logs.contains { l in l.entries.contains { P.cardioEx.contains($0.ex) } } ? apresRegulier(logs, prevues: prevues, cal: cal) : []
        for l in logs.sorted(by: { (quand($0), $0.id) < (quand($1), $1.id) }) where valide(l, prevues: prevues, cardioCompte: regulier.contains(l.id)) {
            let t = quand(l)
            guard comptees.filter({ t.timeIntervalSince($0) < 24 * 3600 }).count < Rewards.maxPaidPer24h else { continue }
            comptees.append(t)
            let d = D.date(l.date)
            out[cle(d, cal), default: []].append(d)
        }
        return out
    }

    /// Semaine couverte par une absence (au moins 4 jours sur 7)
    static func absente(_ lundi: Date, _ absences: [Absence], _ cal: Calendar) -> Bool {
        guard !absences.isEmpty else { return false }
        var n = 0
        for i in 0..<7 {
            guard let j = cal.date(byAdding: .day, value: i, to: lundi) else { continue }
            let s = D.string(j)
            if absences.contains(where: { $0.contains(s) }) { n += 1 }
        }
        return n >= 4
    }

    static func compute(_ logs: [LogItem], absences: [Absence] = [], achats: [Date] = [], decharges: [String] = [],
                        now: Date = Date(), prevues: (LogItem) -> Int = Series.prevues, cal: Calendar = calendrier) -> Serie {
        var s = Serie()
        let semaines = parSemaine(logs, prevues: prevues, cal: cal)
        let courante = lundi(now, cal)
        s.cetteSemaine = semaines[D.string(courante)]?.count ?? 0
        s.enDecharge = decharges.contains(D.string(courante))
        guard let premiere = semaines.keys.map(D.date).min() else {
            s.glacons = min(maxGlacons, achats.filter { $0 <= now }.count)
            return s
        }
        var serie = 0, reserve = 0, semaines3 = 0
        var derniere: (compte: Int, glace: Bool)? = nil
        var achatsRestants = achats.sorted()
        var w = lundi(premiere, cal)
        // Séances du lundi ou du mardi déjà utilisées pour rattraper la semaine d'avant
        var empruntees = 0
        while w < courante {
            guard let suivante = cal.date(byAdding: .weekOfYear, value: 1, to: w) else { break }
            // Glaçons achetés pendant cette semaine
            while let a = achatsRestants.first, a < suivante {
                reserve = min(maxGlacons, reserve + 1)
                achatsRestants.removeFirst()
            }
            let k = D.string(w)
            let jours = semaines[k] ?? []
            let compte = max(0, jours.count - empruntees)
            empruntees = 0
            var glace = false
            var bilan = Serie.Semaine.tenue
            if compte >= minSemaine {
                serie += 1
                if compte >= 3 {
                    semaines3 += 1
                    if semaines3 % 2 == 0 { reserve = min(maxGlacons, reserve + 1) }
                }
            } else if serie == 0 {
                // Pas de série en cours : rien à sauver
                bilan = .manquee
            } else if decharges.contains(k) || absente(w, absences, cal) {
                // Semaine protégée : la série tient sans grandir
                bilan = .protegee
            } else if reserve > 0 {
                reserve -= 1
                glace = true
                bilan = .glace
            } else {
                bilan = .manquee
                // Rattrapage : séances du lundi et du mardi suivants
                let finMardi = cal.date(byAdding: .day, value: 2, to: suivante) ?? suivante
                let tot = (semaines[D.string(suivante)] ?? []).filter { $0 < finMardi }.count
                let manque = minSemaine - compte
                if tot >= manque {
                    empruntees = manque
                    serie += 1
                    bilan = .rattrapee
                } else if suivante == courante && now < finMardi {
                    s.rattrapageAvant = finMardi
                } else {
                    serie = 0
                }
            }
            derniere = (compte, glace)
            s.historique.append(Serie.Bilan(lundi: k, bilan: bilan, seances: compte))
            s.record = max(s.record, serie)
            // Décharge proposée la semaine qui suit chaque palier de 12 semaines
            if compte >= minSemaine, serie > 0, serie % rythmeDecharge == 0, suivante == courante, !decharges.contains(D.string(suivante)) {
                s.dechargeProposee = D.string(suivante)
            }
            w = suivante
        }
        while let a = achatsRestants.first, a <= now {
            reserve = min(maxGlacons, reserve + 1)
            achatsRestants.removeFirst()
        }
        s.glacons = reserve
        let enCours = max(0, s.cetteSemaine - empruntees)
        s.cetteSemaine = enCours
        s.semaines = serie + (enCours >= minSemaine ? 1 : 0)
        s.record = max(s.record, s.semaines)
        if s.rattrapageAvant != nil {
            s.etat = .braise
        } else if s.semaines == 0 {
            s.etat = .eteinte
        } else if let d = derniere, d.glace {
            s.etat = .glace
        } else if let d = derniere, d.compte >= 4 {
            s.etat = .halo
        } else if let d = derniere, d.compte == minSemaine {
            s.etat = .faible
        } else {
            s.etat = .normale
        }
        return s
    }

    /// Bonus d'XP d'une semaine selon le nombre de séances valides
    static func bonus(_ seances: Int) -> Int { seances >= 4 ? bonus4 : seances >= 3 ? bonus3 : 0 }
}

/// Rappels de la série : samedi soir s'il manque des séances pour garder la série,
/// mardi soir si la série est cassée mais encore rattrapable.
enum RappelSerie {
    static let prefix = "serie-"

    /// Moment des rappels pour l'état donné (testable sans notifications)
    static func moments(_ s: Serie, absente: Bool, now: Date, cal: Calendar = Series.calendrier) -> [(String, Date)] {
        var out: [(String, Date)] = []
        let lundi = Series.lundi(now, cal)
        if s.cetteSemaine < Series.minSemaine, !s.enDecharge, !absente,
           let sam = cal.date(byAdding: .day, value: 5, to: lundi),
           let t = cal.date(bySettingHour: 19, minute: 3, second: 0, of: sam), t > now {
            out.append(("samedi", t))
        }
        if let fin = s.rattrapageAvant, let mar = cal.date(byAdding: .day, value: -1, to: fin),
           let t = cal.date(bySettingHour: 18, minute: 3, second: 0, of: mar), t > now {
            out.append(("mardi", t))
        }
        return out
    }

    static func reschedule(_ store: Store, now: Date = Date()) {
        guard !Store.isUITest else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [prefix + "samedi", prefix + "mardi"])
        let s = store.serie, cal = Series.calendrier
        let absente = Series.absente(Series.lundi(now, cal), store.data.absences, cal)
        for (id, t) in moments(s, absente: absente, now: now, cal: cal) {
            let manque = Series.minSemaine - s.cetteSemaine
            let body = id == "samedi"
                ? (manque >= 2 ? String(localized: "Encore 2 séances cette semaine pour garder ta série de \(s.semaines) semaines.")
                               : String(localized: "Encore 1 séance cette semaine pour garder ta série de \(s.semaines) semaines."))
                : String(localized: "Dernier jour pour rallumer ta série de \(s.semaines) semaines : une séance avant minuit.")
            Notif.schedule(id: prefix + id, at: t, title: L("Ta série"), body: body, sound: Prefs.sound ? .default : nil, urgent: false)
        }
    }
}
