import Foundation
import UserNotifications

/// Flamme sur 7 jours glissants : au moins 2 séances valides (une par jour) sur les 7 derniers jours comptés la gardent allumée.
/// Les jours d'absence et d'une semaine de décharge acceptée sont mis en pause (sauf s'il y a une séance).
/// Sous 2 séances, la flamme est en danger 2 jours : une séance la sauve (rattrapage, une fois tous les 14 jours), puis il faut
/// 2 nouvelles séances dans les 7 jours. Sinon un glaçon la protège 5 jours (un seul par arrêt), sinon elle s'éteint.
/// Les bonus d'XP restent par semaine calendaire. Tout est recalculé depuis l'historique ; seuls les achats de glaçons
/// et les décharges acceptées sont stockés.
struct Serie: Equatable {
    enum Etat: String { case normale, halo, faible, glace, braise, eteinte }
    /// Un jour de la frise
    enum Jour: String { case seance, rattrapage, glace, pause, vide }

    /// Jours de flamme : +1 par jour allumée ou en danger, rien glacée ou en pause
    var jours = 0
    /// Plus longue flamme atteinte (jours)
    var record = 0
    /// Jour de la première séance de la flamme en cours
    var depuis: Date? = nil
    /// Séances comptées sur les 7 derniers jours (une par jour ; après un rattrapage, seulement les nouvelles)
    var sept = 0
    /// Séances valides cette semaine, du lundi au dimanche (bonus d'XP)
    var cetteSemaine = 0
    /// Glaçons en réserve (2 au plus)
    var glacons = 0
    var etat: Etat = .eteinte
    /// Dernier jour pour faire une séance : allumée, avant le danger ; en danger ou glacée, avant que la flamme s'éteigne ;
    /// éteinte avec une séance sur les 7 derniers jours, pour l'allumer
    var echeance: Date? = nil
    /// Séances à faire d'ici l'échéance (2 après un rattrapage)
    var manque = 1
    /// Plus aucun filet (rattrapage ou glaçon) si l'échéance passe
    var sansFilet = false
    /// Semaine de décharge proposée (lundi, « aaaa-mm-jj ») et pas encore acceptée
    var dechargeProposee: String? = nil
    /// Cette semaine est une semaine de décharge acceptée
    var enDecharge = false
    /// 4 semaines du lundi au dimanche, la semaine en cours en dernier (jours à venir compris)
    var frise: [Jour] = []

    /// Palier de la flamme (0 = orange … 16 = cinq couleurs, 17 = légendaire) et taille (0 petite … 2 grande)
    var palier: Int { jours >= Series.legendaire ? 17 : max(0, (jours - 1) / Series.parPalier) }
    var taille: Int { jours >= Series.legendaire ? 2 : max(0, (jours - 1) % Series.parPalier / 7) }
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
    static let minSept = 2
    static let bonus3 = 100
    static let bonus4 = 250
    static let plafondSemaine = 1000
    static let prixGlacon = 300
    static let maxGlacons = 2
    static let joursDanger = 2
    static let joursGlacon = 5
    /// Rattrapage gratuit au plus une fois sur ce nombre de jours
    static let ecartRattrapage = 14
    /// Une semaine de décharge proposée tous les 84 jours de flamme
    static let rythmeDecharge = 84
    /// Couleur suivante tous les 21 jours ; flamme légendaire à 364 jours
    static let parPalier = 21
    static let legendaire = 364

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

    /// Jour en pause : absence ou semaine de décharge acceptée
    static func enPause(_ j: String, absences: [Absence], decharges: [String], cal: Calendar = calendrier) -> Bool {
        decharges.contains(cle(D.date(j), cal)) || absences.contains { $0.contains(j) }
    }

    private enum Etape { case eteinte, allumee, danger(Int), glacee(Int) }

    static func compute(_ logs: [LogItem], absences: [Absence] = [], achats: [Date] = [], decharges: [String] = [],
                        now: Date = Date(), prevues: (LogItem) -> Int = Series.prevues, cal: Calendar = calendrier) -> Serie {
        var s = Serie()
        let semaines = parSemaine(logs, prevues: prevues, cal: cal)
        // Au plus une séance par jour compte
        let seances = Set(semaines.values.joined().map(D.string))
        let auj = cal.startOfDay(for: now)
        func pause(_ j: String) -> Bool { !seances.contains(j) && enPause(j, absences: absences, decharges: decharges, cal: cal) }
        func lendemain(_ d: Date) -> Date { cal.date(byAdding: .day, value: 1, to: d) ?? d.addingTimeInterval(86_400) }
        s.cetteSemaine = semaines[cle(now, cal)]?.count ?? 0
        s.enDecharge = decharges.contains(cle(now, cal))
        let achatsTries = achats.sorted()
        var reserve = 0, semaines3 = 0, iAchat = 0
        var etape = Etape.eteinte
        // Positions des jours comptés (jours en pause sautés) ; séances à la position `plancher` ou avant : ignorées
        var pos = -1, plancher = Int.min / 2, dernierRattrapage: Int? = nil
        var faites: [Int] = []
        var dates: [Date] = []   // date de chaque jour compté
        var marques: [String: Serie.Jour] = [:]
        var aujCompte = false
        func dans7(_ p: Int) -> Int {
            var n = 0
            for f in faites.reversed() { if f > p { continue }; if f <= max(plancher, p - 7) { break }; n += 1 }
            return n
        }
        func rattrapagePossible(_ p: Int) -> Bool { dernierRattrapage.map { p - $0 >= ecartRattrapage } ?? true }
        if let premier = seances.map(D.date).min() {
            var j = cal.startOfDay(for: premier)
            while j <= auj {
                let k = D.string(j), estAuj = j == auj
                // Semaine terminée à 3 séances ou plus : un glaçon toutes les 2 semaines
                if cal.component(.weekday, from: j) == 2, j > cal.startOfDay(for: premier),
                   (semaines[cle(j.addingTimeInterval(-43_200), cal)]?.count ?? 0) >= 3 {
                    semaines3 += 1
                    if semaines3 % 2 == 0 { reserve = min(maxGlacons, reserve + 1) }
                }
                while iAchat < achatsTries.count, achatsTries[iAchat] < lendemain(j) {
                    reserve = min(maxGlacons, reserve + 1); iAchat += 1
                }
                if pause(k) { marques[k] = .pause; j = lendemain(j); continue }
                pos += 1
                dates.append(j)
                aujCompte = estAuj
                let seance = seances.contains(k)
                if seance { faites.append(pos) }
                var marque: Serie.Jour = seance ? .seance : .vide
                switch etape {
                case .eteinte:
                    if seance, dans7(pos) >= minSept {
                        etape = .allumee
                        let premiere = faites.first { $0 > max(plancher, pos - 7) } ?? pos
                        s.jours = pos - premiere + 1
                        s.depuis = dates[premiere]
                    }
                case .allumee:
                    s.jours += 1
                case .danger(let reste):
                    s.jours += 1
                    if seance { etape = .allumee; plancher = pos; marque = .rattrapage }
                    else if !estAuj {
                        if reste > 1 { etape = .danger(reste - 1) }
                        else if reserve > 0 { reserve -= 1; etape = .glacee(joursGlacon) }
                        else { etape = .eteinte; plancher = pos; s.jours = 0; s.depuis = nil }
                    }
                case .glacee(let reste):
                    if seance { etape = .allumee; plancher = pos; s.jours += 1; marque = .rattrapage }
                    else {
                        marque = .glace
                        if !estAuj {
                            if reste > 1 { etape = .glacee(reste - 1) } else { etape = .eteinte; plancher = pos; s.jours = 0; s.depuis = nil }
                        }
                    }
                }
                // Fin de journée (pas aujourd'hui : la journée n'est pas finie) : sous 2 séances, la flamme décroche
                if case .allumee = etape, !estAuj, pos - plancher >= 7, dans7(pos) < minSept {
                    if rattrapagePossible(pos + 1) { etape = .danger(joursDanger); dernierRattrapage = pos + 1 }
                    else if reserve > 0 { reserve -= 1; etape = .glacee(joursGlacon) }
                    else { etape = .eteinte; plancher = pos; s.jours = 0; s.depuis = nil }
                }
                marques[k] = marque
                s.record = max(s.record, s.jours)
                j = lendemain(j)
            }
        }
        while iAchat < achatsTries.count, achatsTries[iAchat] <= now { reserve = min(maxGlacons, reserve + 1); iAchat += 1 }
        s.glacons = reserve
        s.sept = max(0, dans7(pos))
        // Échéance : premier jour compté à venir (aujourd'hui compris) où, sans nouvelle séance, la flamme décrocherait
        var cible: Int? = nil
        switch etape {
        case .eteinte:
            s.etat = s.record > 0 ? .braise : .eteinte
            // Une séance dans les 7 derniers jours : la suivante doit venir avant qu'elle sorte de la fenêtre
            if let f = faites.first(where: { $0 > max(plancher, pos - 7) && $0 <= pos }) { cible = f + 6 }
        case .allumee:
            let avant = cal.date(byAdding: .day, value: -7, to: now) ?? now
            s.etat = (semaines[cle(avant, cal)]?.count ?? 0) >= 4 ? .halo : .normale
            var q = aujCompte ? pos : pos + 1
            while q < pos + 60 {
                if q - plancher >= 7, dans7(q) < minSept { cible = q; break }
                q += 1
            }
            if let q = cible {
                s.manque = minSept - dans7(q)
                s.sansFilet = !rattrapagePossible(q + 1) && reserve == 0
            }
        case .danger(let reste):
            s.etat = .faible
            cible = pos + reste - (aujCompte ? 1 : 0)
            s.sansFilet = reserve == 0
        case .glacee(let reste):
            s.etat = .glace
            cible = pos + reste - (aujCompte ? 1 : 0)
            s.sansFilet = true
        }
        // Position → date, en sautant les jours en pause à venir
        if let cible {
            var d = aujCompte ? auj : lendemain(auj), q = aujCompte ? pos : pos + 1
            for _ in 0..<120 {
                if pause(D.string(d)) { d = lendemain(d); continue }
                if q == cible { s.echeance = d; break }
                q += 1; d = lendemain(d)
            }
        }
        // Frise : 4 semaines du lundi au dimanche, la semaine en cours en dernier
        var d = cal.date(byAdding: .day, value: -21, to: lundi(now, cal)) ?? auj
        for _ in 0..<28 {
            let k = D.string(d)
            s.frise.append(marques[k] ?? (pause(k) ? .pause : .vide))
            d = lendemain(d)
        }
        // Décharge proposée la semaine suivante, à chaque tranche de 84 jours de flamme
        if s.etat == .normale || s.etat == .halo, s.jours >= rythmeDecharge, s.jours % rythmeDecharge < 7, !s.enDecharge,
           let prochain = cal.date(byAdding: .day, value: 7, to: lundi(now, cal)),
           let recent = cal.date(byAdding: .day, value: -rythmeDecharge, to: auj),
           !decharges.contains(where: { D.date($0) > recent }) {
            s.dechargeProposee = D.string(prochain)
        }
        return s
    }

    /// Bonus d'XP d'une semaine selon le nombre de séances valides
    static func bonus(_ seances: Int) -> Int { seances >= 4 ? bonus4 : seances >= 3 ? bonus3 : 0 }
}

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

    static func reschedule(_ store: Store, now: Date = Date()) {
        guard !Store.isUITest else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [prefix + "samedi", prefix + "mardi", prefix + "veille", prefix + "jour"])
        let s = store.serie
        for (id, t) in moments(s, now: now) {
            let quoi = s.manque >= 2 ? L("2 séances") : L("une séance")
            let body = id == "veille"
                ? String(localized: "Ta flamme de \(s.jours) jours : \(quoi) d'ici demain soir pour la garder.")
                : String(localized: "Dernier jour pour garder ta flamme de \(s.jours) jours : \(quoi) avant minuit.")
            Notif.schedule(id: prefix + id, at: t, title: L("Ta flamme"), body: body, sound: Prefs.sound ? .default : nil, urgent: false)
        }
    }
}
