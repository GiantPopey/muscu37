import Foundation
import Observation
import UIKit

/// Une charge enregistrée pour un exercice d'une séance.
struct Entry: Codable, Hashable {
    var ex: String
    var fmt: String
    var kg: Double
    var ok: Bool
    /// Étape (index dans la séance) à laquelle l'exercice appartenait
    var step: Int? = nil
    /// "ok" = toutes les séries réussies, "part" = en partie, "skip" = pas fait
    var res: String? = nil
    /// En partie : dernière série réussie par cycle (3…7), ou nombre de séries pour Force/classique
    var last: [Int]? = nil
    /// Pas fait : raison facultative
    var why: String? = nil
    /// Ressenti : 0 trop facile, 1 facile, 2 normal, 3 difficile, 4 très difficile
    var feel: Int? = nil
    /// Étape validée en moins de la moitié de son temps prévu : enregistrée, mais sans XP ni record
    var fast: Bool? = nil
    /// Étape déclarée après coup (séance restée ouverte) : 20 XP, sans bonus « parfait » ni record
    var decl: Bool? = nil
    /// Exercice ajouté en plus du programme (en modifiant la séance) : compté dans l'historique et les charges, sans XP
    var extra: Bool? = nil
    /// Charge telle qu'enregistrée à la fin de la séance : une correction vers le haut ne fait pas de record
    var kg0: Double? = nil
    /// Coché après l'enregistrement : compte dans l'historique, sans record
    var late: Bool? = nil
    /// Cardio, facultatif : calories affichées par l'appareil, résistance (allure tranquille ; ou forte puis facile)
    var kcal: Int? = nil
    var resist: [Int]? = nil
    /// Cardio : minutes notées à la main (vélo coché sans le coach) et distance affichée par l'appareil
    var mins: Int? = nil
    var km: Double? = nil

    init(ex: String, fmt: String, kg: Double, ok: Bool, step: Int? = nil, res: String? = nil,
         last: [Int]? = nil, why: String? = nil, feel: Int? = nil, fast: Bool? = nil, decl: Bool? = nil) {
        self.ex = ex; self.fmt = fmt; self.kg = kg; self.ok = ok; self.step = step
        self.res = res; self.last = last; self.why = why; self.feel = feel; self.fast = fast; self.decl = decl
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ex = try c.decode(String.self, forKey: .ex)
        fmt = try c.decode(String.self, forKey: .fmt)
        kg = try c.decode(Double.self, forKey: .kg)
        ok = (try? c.decode(Bool.self, forKey: .ok)) ?? false
        step = try? c.decode(Int.self, forKey: .step)
        res = try? c.decode(String.self, forKey: .res)
        last = try? c.decode([Int].self, forKey: .last)
        why = try? c.decode(String.self, forKey: .why)
        feel = try? c.decode(Int.self, forKey: .feel)
        fast = try? c.decode(Bool.self, forKey: .fast)
        decl = try? c.decode(Bool.self, forKey: .decl)
        extra = try? c.decode(Bool.self, forKey: .extra)
        kg0 = try? c.decode(Double.self, forKey: .kg0)
        late = try? c.decode(Bool.self, forKey: .late)
        kcal = try? c.decode(Int.self, forKey: .kcal)
        resist = try? c.decode([Int].self, forKey: .resist)
        mins = try? c.decode(Int.self, forKey: .mins)
        km = try? c.decode(Double.self, forKey: .km)
    }
    /// Charge qui compte pour les records
    var recordKg: Double { min(kg, kg0 ?? kg) }
    /// Résultat, y compris pour les anciennes séances (avant la v2 : seulement « réussi » ou non)
    var result: String { res ?? (ok ? "ok" : "part") }
}

struct LogItem: Codable, Identifiable, Hashable {
    var id: String
    var date: String
    var day: String
    var week: String
    var entries: [Entry]
    /// Début et fin de la séance, temps actif (sans les pauses)
    var start: Date? = nil
    var end: Date? = nil
    var active: Double? = nil
    /// Durées par étape : total, séries et repos (secondes)
    var timing: [BlockTiming]? = nil
    /// Séance clôturée automatiquement (pas terminée à la main)
    var auto: Bool? = nil
    /// XP de la séance au moment de l'enregistrement : une modification peut la baisser, jamais la monter
    var xpCap: Int? = nil
    /// Ordre dans lequel les étapes ont été terminées (les 8 premières rapportent de l'XP)
    var order: [Int]? = nil
    /// Écrite dans Santé par l'entraînement en direct (pas besoin de l'écrire une 2e fois)
    var live: Bool? = nil
    /// Temps d'échauffement (secondes) ; absent s'il a duré moins de 3 min (compté comme sauté)
    var warm: Int? = nil
    /// Inactivité déduite de la durée et des calories
    var coupures: [Coupure]? = nil
    /// Durée totale, sans l'inactivité
    var duree: TimeInterval? {
        guard let s = start, let e = end else { return nil }
        return max(0, e.timeIntervalSince(s) - (coupures ?? []).reduce(0) { $0 + $1.duree })
    }
}

struct BlockTiming: Codable, Hashable {
    var step: Int
    var total: Int
    var work: [Int]
    var rest: [Int]
    /// Fin réelle de l'étape (pour placer le vélo à sa vraie heure dans Santé)
    var end: Date? = nil
}

/// Chronométrage d'une série ou d'un repos pendant la séance
struct TimeMark: Codable, Hashable {
    var b: Int
    var x: String
    var l: String
    var w: Bool
    var warm: Bool
    var s: Date
    var e: Date?
    /// Place de la série dans l'étape (sans l'échauffement) : une série refaite compte une fois, une série sautée jamais
    var i: Int? = nil
}

/// Temps d'inactivité pendant une séance (app fermée, séance abandonnée puis restaurée) : ni durée, ni calories
struct Coupure: Codable, Hashable {
    var s: Date
    var e: Date
    var duree: TimeInterval { max(0, e.timeIntervalSince(s)) }
}

/// Séance abandonnée, gardée 24 h au cas où
struct Abandon: Codable {
    var date: Date
    var day: String
    var week: String
    /// Clé du brouillon (date de début, jour, semaine)
    var cle: String
    var draft: Draft
    /// Où en était le coach
    var coach: CoachSave? = nil
    static let garde: TimeInterval = 24 * 3600
    func valable(_ now: Date = Date()) -> Bool { now.timeIntervalSince(date) < Abandon.garde }
}

/// Remontée progressive des charges après une longue pause
struct Ramp: Codable, Hashable {
    var target: Double
    var inc: Double
    var since: String
}

struct Weigh: Codable, Identifiable, Hashable {
    var id: String
    var date: String
    var kg: Double
    var source: String? = nil   // nil = saisie dans l'app, "sante" = importée de Santé
}

/// Résultat d'un exercice pendant la séance en cours.
struct ExRes: Codable, Hashable {
    var state: String           // "ok", "part", "skip"
    var last: [Int]? = nil
    var why: String? = nil
    var feel: Int? = nil
    var kcal: Int? = nil
    var resist: [Int]? = nil
    var mins: Int? = nil
    var km: Double? = nil
}

/// Résultats et séries d'une étape avant de la refaire
struct EtapeAvant: Codable {
    var block: Int
    var res: [String: ExRes]
    var times: [TimeMark]
    /// Charges et remplacements d'alors : une charge changée en refaisant l'étape ne doit pas passer pour l'ancienne
    var kg: [String: Double] = [:]
    var swap: [String: String] = [:]
}

struct Draft: Codable {
    var started: Date? = nil
    var kg: [String: Double] = [:]
    var res: [String: ExRes] = [:]
    /// Remplacements pour cette séance : exercice prévu → exercice fait
    var swap: [String: String] = [:]
    /// Étapes déjà récompensées (pour ne montrer les XP qu'une fois)
    var rewarded: [Int] = []
    /// Suggestions de charge déjà traitées pour cette séance
    var advised: Bool = false
    /// Chronométrage des séries et des repos
    var times: [TimeMark] = []
    /// Temps passé en pause (secondes)
    var pausedSecs: Double = 0
    /// Échauffement fait ou passé (ancien format, une seule fois par séance)
    var warmDone: Bool = false
    /// Parties déjà échauffées dans cette séance : « haut », « bas »
    var warmed: [String] = []
    /// Étapes déclarées après coup, et quand (une seule fois par séance)
    var declared: [Int] = []
    var declaredAt: Date? = nil
    /// Effort confirmé par Santé (fréquence cardiaque d'une montre) : XP complets pour les étapes déclarées
    var confirmed: Bool = false
    /// Étapes abandonnées en gardant leurs séries : on peut les reprendre
    var gardees: [Int] = []
    /// Dernière modification, et temps d'inactivité déjà repérés
    var touche: Date? = nil
    var coupures: [Coupure] = []
    /// Séance restaurée : les 6 h repartent d'ici
    var reouverte: Date? = nil
    /// Étape en train d'être refaite : son ancien résultat revient si elle n'est pas terminée
    var avant: EtapeAvant? = nil

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        started = try? c.decode(Date.self, forKey: .started)
        kg = (try? c.decode([String: Double].self, forKey: .kg)) ?? [:]
        res = (try? c.decode([String: ExRes].self, forKey: .res)) ?? [:]
        swap = (try? c.decode([String: String].self, forKey: .swap)) ?? [:]
        rewarded = (try? c.decode([Int].self, forKey: .rewarded)) ?? []
        advised = (try? c.decode(Bool.self, forKey: .advised)) ?? false
        times = (try? c.decode([TimeMark].self, forKey: .times)) ?? []
        pausedSecs = (try? c.decode(Double.self, forKey: .pausedSecs)) ?? 0
        warmDone = (try? c.decode(Bool.self, forKey: .warmDone)) ?? false
        warmed = (try? c.decode([String].self, forKey: .warmed)) ?? []
        declared = (try? c.decode([Int].self, forKey: .declared)) ?? []
        declaredAt = try? c.decode(Date.self, forKey: .declaredAt)
        confirmed = (try? c.decode(Bool.self, forKey: .confirmed)) ?? false
        gardees = (try? c.decode([Int].self, forKey: .gardees)) ?? []
        touche = try? c.decode(Date.self, forKey: .touche)
        coupures = (try? c.decode([Coupure].self, forKey: .coupures)) ?? []
        reouverte = try? c.decode(Date.self, forKey: .reouverte)
        avant = try? c.decode(EtapeAvant.self, forKey: .avant)
    }
    /// Dernière action notée dans la séance
    var lastActivity: Date? { (times.map(\.s) + times.compactMap(\.e) + [started, declaredAt, touche].compactMap { $0 }).max() }
    /// Ouverte depuis : son début, ou sa restauration
    var ouverteDepuis: Date? { reouverte ?? startedAt }
    /// Début de la séance (première action notée)
    var startedAt: Date? { started ?? times.map(\.s).min() ?? declaredAt }
    /// Séance encore ouverte : moins de 6 h depuis son début (pas « le même jour » : pense aux oiseaux de nuit)
    func isOpen(_ now: Date = Date()) -> Bool {
        guard let s = ouverteDepuis else { return false }
        return now.timeIntervalSince(s) < Store.openWindow
    }
    var isEmpty: Bool { started == nil && kg.isEmpty && res.isEmpty && times.isEmpty }
    /// Séries déjà faites (hors échauffement)
    var doneSets: Int { times.filter { $0.w && !$0.warm && $0.e != nil }.count }
}

struct CoachSave: Codable {
    var date: String
    var day: String
    var week: String
    var block: Int
    var at: Int
    var end: Date?
    var paused: Double? = nil
    var free: Int? = nil
    /// Les étapes incluent l'échauffement
    var warm: Bool? = nil
}
