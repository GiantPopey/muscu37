import Foundation
import SwiftUI

/// Ce qu'une séance a rapporté : étapes payées, étapes toutes réussies, records
struct GainSeance: Equatable { var etapes = 0, reussies = 0, records = 0 }

/// Progression calculée à partir de l'historique : rien n'est stocké à part,
/// donc impossible de « tricher » ou de désynchroniser les XP.
struct Progression: Equatable {
    var xp = 0
    var level = 1
    var levelStart = 0        // XP au début du niveau
    var levelEnd = 100        // XP pour passer au niveau suivant
    var records = 0
    var perfect = 0
    /// Plus longue flamme, en jours (renseignée par le Store, voir Series)
    var joursFlamme = 0
    var sessions = 0
    /// XP rapportée par chaque séance (étapes et records)
    var perLog: [String: Int] = [:]
    var detail: [String: GainSeance] = [:]

    var rank: Int { Ranks.rank(forLevel: level) }
    /// XP gagnés depuis le début du rang : ce qu'un achat peut dépenser sans changer de rang
    var xpDuRang: Int { xp - Rewards.xpAt(level: Ranks.list[rank - 1].from) }
    var levelProgress: Double { Double(xp - levelStart) / Double(max(levelEnd - levelStart, 1)) }
    /// Avancement vers le rang suivant (0…1), en XP
    var nextRankProgress: Double {
        guard let next = Ranks.list.first(where: { $0.from > level }) else { return 1 }
        let a = Rewards.xpAt(level: Ranks.list[rank - 1].from), b = Rewards.xpAt(level: next.from)
        return min(max(Double(xp - a) / Double(max(b - a, 1)), 0), 1)
    }
}

enum Rewards {
    static let stepXP = 20
    static let perfectStepXP = 20
    static let recordXP = 30
    /// Séances qui rapportent des XP d'étape sur 24 h glissantes
    static let maxPaidPer24h = 2
    /// Étapes qui rapportent de l'XP dans une séance (les suivantes sont enregistrées sans XP)
    static let maxPaidSteps = 8

    /// XP pour passer du niveau n au niveau n + 1 (table C) : 300 au niveau 1, puis chaque niveau demande un peu plus
    /// que le précédent, et l'écart grandit (+10 au début, +88 à la fin) : ≈ 208 000 XP au bout du niveau 100
    static func cost(_ n: Int) -> Int {
        let k = max(n, 1) - 1
        return 300 + 10 * k + (k * (k - 1) * 128_500 + 161_700) / 323_400
    }
    /// XP cumulés au début de chaque niveau (index = niveau, jusqu'à 101 = fin du niveau 100)
    private static let debut: [Int] = (1...100).reduce(into: [0, 0]) { $0.append($0.last! + cost($1)) }
    static func xpAt(level n: Int) -> Int { debut[min(max(n, 1), 101)] }
    static func niveau(_ xp: Int) -> Int { (1...100).last { xp >= xpAt(level: $0) } ?? 1 }

    /// XP d'une étape : terminée (+20), et tout réussi (+20)
    /// Clé de comparaison d'un vélo : exercice, type (tranquille / fractionné) et durée prévue
    static func bikeKey(_ e: Entry, in l: LogItem) -> String { e.ex + "|" + e.fmt + "|" + String(Int(Series.planned(e, in: l))) }
    /// Ce qui fait un record de vélo : calories et distance, seulement si elles ont été notées
    static func bikeMetrics(_ e: some CardioData) -> [(String, Double?)] { [("kcal", e.kcal.map(Double.init)), ("km", e.km)] }

    static func stepXP(_ results: [String]) -> Int {
        guard !results.isEmpty, results.contains(where: { $0 != "skip" }) else { return 0 }
        return stepXP + (results.allSatisfy { $0 == "ok" } ? perfectStepXP : 0)
    }

    /// `bonus` faux : sans les bonus de semaine (XP des étapes et des records seulement, plafond compris)
    static func compute(_ logs: [LogItem], glaconsAchetes: Int = 0, prevues: (LogItem) -> Int = Series.prevues, bonus: Bool = true) -> Progression {
        var p = Progression()
        var best: [String: Double] = [:]
        var weeks: [String: Int] = [:]
        var weekXP: [String: Int] = [:]
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        // Ordre chronologique réel (deux séances peuvent avoir lieu le même jour)
        func when(_ l: LogItem) -> Date { l.start ?? D.date(l.date) }
        var paid: [Date] = []
        for l in logs.sorted(by: { (when($0), $0.id) < (when($1), $1.id) }) {
            p.sessions += 1
            var lx = 0, gain = GainSeance()
            // XP par étape : au plus 2 séances récompensées sur 24 h glissantes (on peut enchaîner deux séances, pas plus)
            let t = when(l)
            let recent = paid.filter { t.timeIntervalSince($0) < 24 * 3600 }.count
            if recent < maxPaidPer24h {
                var byStep: [Int: [String]] = [:]
                var declared: Set<Int> = []
                // Une étape validée trop vite est enregistrée mais ne rapporte rien
                for (i, e) in l.entries.enumerated() where e.fast != true && e.extra != true {
                    let k = e.step ?? 1000 + i
                    byStep[k, default: []].append(e.result)
                    if e.decl == true { declared.insert(k) }
                }
                // Étape déclarée après coup : seulement les XP d'étape terminée
                // Au plus 8 étapes rapportées par séance : les 8 premières terminées
                let order = l.order ?? []
                let ranked = byStep.keys.sorted { (order.firstIndex(of: $0) ?? 10_000 + $0) < (order.firstIndex(of: $1) ?? 10_000 + $1) }
                for k in ranked.prefix(maxPaidSteps) {
                    let r = byStep[k] ?? []
                    let x = declared.contains(k) ? (r.contains { $0 != "skip" } ? stepXP : 0) : stepXP(r)
                    lx += x
                    if x > 0 { gain.etapes += 1 }
                    if x > stepXP { gain.reussies += 1 }
                }
                if !byStep.isEmpty { paid.append(t) }
            }
            let planned = l.entries.filter { $0.extra != true }
            if !planned.isEmpty && planned.allSatisfy({ $0.result == "ok" && $0.decl != true }) { p.perfect += 1 }
            // Records : charge réussie plus lourde que toutes les précédentes du même exercice et format
            // (un exercice ajouté en plus compte comme référence, mais ne rapporte pas de record)
            for e in l.entries where e.result == "ok" && e.fast != true && e.decl != true {
                // Vélo : records de calories et de distance, contre les vélos de même type et même durée prévue
                let keys: [(String, Double?)] = P.cardioEx.contains(e.ex)
                    ? Rewards.bikeMetrics(e).map { (Rewards.bikeKey(e, in: l) + "|" + $0.0, $0.1) }
                    : [(e.ex + "|" + e.fmt, e.recordKg)]
                for (k, v) in keys {
                    guard let v else { continue }
                    if e.extra != true, e.late != true, let b = best[k], v > b { lx += recordXP; p.records += 1; gain.records += 1 }
                    best[k] = max(best[k] ?? 0, v)
                }
            }
            if let c = l.xpCap { lx = min(lx, c) }
            p.perLog[l.id] = lx
            p.detail[l.id] = gain
            let d = D.date(l.date)
            weekXP[Series.cle(d, cal), default: 0] += lx
            let w = "\(cal.component(.yearForWeekOfYear, from: d))-\(cal.component(.weekOfYear, from: d))"
            weeks[w, default: 0] += 1
        }
        // Bonus de semaine (3 ou 4 séances valides), puis plafond de 1000 XP par semaine, bonus compris
        let valides = bonus ? Series.parSemaine(logs, prevues: prevues, cal: cal) : [:]
        for k in Set(weekXP.keys).union(valides.keys) {
            p.xp += min(Series.plafondSemaine, (weekXP[k] ?? 0) + Series.bonus(valides[k]?.count ?? 0))
        }
        // Glaçons achetés
        p.xp = max(0, p.xp - glaconsAchetes * Series.prixGlacon)
        let lv = niveau(p.xp)
        p.level = lv
        p.levelStart = xpAt(level: lv)
        p.levelEnd = xpAt(level: lv + 1)
        return p
    }
}

struct Rank: Identifiable {
    var id: Int
    var name: String
    var from: Int
    var to: Int
    /// Pose de compétition du personnage
    var pose: String
    var image: String
    var ring: (Color, Color)
}

enum Ranks {
    static let list: [Rank] = [
        Rank(id: 1, name: L("Recrue"), from: 1, to: 3, pose: L("Double biceps de bébé"), image: "rang1", ring: (Color(hex: 0x8E8A84), Color(hex: 0x55514C))),
        Rank(id: 2, name: L("Apprenti"), from: 4, to: 6, pose: L("Premier biceps"), image: "rang2", ring: (Color(hex: 0x9C7A5B), Color(hex: 0x5A4230))),
        Rank(id: 3, name: L("Régulier"), from: 7, to: 9, pose: L("Relâché de face"), image: "rang3", ring: (Color(hex: 0xC07A3A), Color(hex: 0x6E4220))),
        Rank(id: 4, name: L("Solide"), from: 10, to: 14, pose: L("Écarté des dorsaux"), image: "rang4", ring: (Color(hex: 0xE4E8EC), Color(hex: 0x7D8790))),
        Rank(id: 5, name: L("Costaud"), from: 15, to: 19, pose: L("Poitrine de profil"), image: "rang5", ring: (Color(hex: 0x4FC39A), Color(hex: 0x1C7556))),
        Rank(id: 6, name: L("Athlète"), from: 20, to: 29, pose: L("Triceps de profil"), image: "rang6", ring: (Color(hex: 0x4D8DF0), Color(hex: 0x1A3C96))),
        Rank(id: 7, name: L("Élite"), from: 30, to: 39, pose: L("Abdos et cuisse"), image: "rang7", ring: (Color(hex: 0xB46BF5), Color(hex: 0x5420A6))),
        Rank(id: 8, name: L("Champion"), from: 40, to: 59, pose: L("Most muscular"), image: "rang8", ring: (Color(hex: 0xFFD54A), Color(hex: 0xA86F00))),
        Rank(id: 9, name: L("Légende"), from: 60, to: 79, pose: L("Double biceps de dos"), image: "rang9", ring: (Color(hex: 0xFF4D6D), Color(hex: 0x940C2A))),
        Rank(id: 10, name: L("Titan"), from: 80, to: 100, pose: L("Double biceps du champion"), image: "rang10", ring: (Color(hex: 0xFFC400), Color(hex: 0xFF1E00)))
    ]
    static func rank(forLevel l: Int) -> Int { list.last(where: { $0.from <= l })?.id ?? 1 }
    static func get(_ id: Int) -> Rank { list[min(max(id, 1), list.count) - 1] }
}

enum Rarity: String {
    case commun = "Commun", rare = "Rare", epique = "Épique", legendaire = "Légendaire", mythique = "Mythique"
    var color: Color {
        switch self {
        case .commun: return Color(hex: 0x5C5C60)
        case .rare: return Color(hex: 0x1D63B8)
        case .epique: return Color(hex: 0x6D28D9)
        case .legendaire: return Color(hex: 0xA86F00)
        case .mythique: return Color(hex: 0xB0337A)
        }
    }
    var shiny: Bool { self == .epique || self == .legendaire || self == .mythique }
    var label: String { L(rawValue) }
}

struct Skin: Identifiable {
    enum Need { case none, level(Int), records(Int), perfect(Int), jours(Int), levelRecords(Int, Int) }
    var id: String
    var name: String
    var rarity: Rarity
    var bar: Color
    var plate: (Color, Color)
    var inner: Color
    var need: Need

    var condition: String {
        switch need {
        case .none: return L("Offerte")
        case .level(let n): return String(localized: "Atteindre le niveau \(n)")
        case .records(let n): return String(localized: "\(n) records personnels")
        case .perfect(let n): return String(localized: "\(n) séances parfaites")
        case .jours(let n): return String(localized: "Flamme de \(n) jours")
        case .levelRecords(let l, let r): return String(localized: "Niveau \(l) et \(r) records")
        }
    }

    /// Avancement par condition : (libellé, valeur, objectif)
    func progress(_ p: Progression) -> [(String, Int, Int)] {
        switch need {
        case .none: return []
        case .level(let n): return [(L("Niveau"), p.level, n)]
        case .records(let n): return [(L("Records personnels"), p.records, n)]
        case .perfect(let n): return [(L("Séances parfaites"), p.perfect, n)]
        case .jours(let n): return [(L("Jours de flamme"), p.joursFlamme, n)]
        case .levelRecords(let l, let r): return [(L("Niveau"), p.level, l), (L("Records personnels"), p.records, r)]
        }
    }
}

enum Skins {
    static let all: [Skin] = [
        Skin(id: "acier", name: L("Acier"), rarity: .commun, bar: Color(hex: 0x9AA3AD), plate: (Color(hex: 0x4A4A4E), Color(hex: 0x2A2A2E)), inner: Color(hex: 0x0B0B0C), need: .none),
        Skin(id: "bois", name: L("Bois"), rarity: .commun, bar: Color(hex: 0x9AA3AD), plate: (Color(hex: 0xB07D45), Color(hex: 0x7A5028)), inner: Color(hex: 0x5A3A1C), need: .level(3)),
        Skin(id: "chrome", name: L("Chrome"), rarity: .rare, bar: Color(hex: 0x9AA3AD), plate: (Color(hex: 0xF2F5F8), Color(hex: 0x8C97A3)), inner: Color(hex: 0x6B7580), need: .level(5)),
        Skin(id: "framboise", name: L("Framboise"), rarity: .rare, bar: Color(hex: 0x9AA3AD), plate: (Color(hex: 0xF0476A), Color(hex: 0xA3112F)), inner: Color(hex: 0x0B0B0C), need: .jours(28)),
        Skin(id: "titane", name: L("Titane"), rarity: .epique, bar: Color(hex: 0x7D8790), plate: (Color(hex: 0xC9D6E3), Color(hex: 0x55606B)), inner: Color(hex: 0x2A2F35), need: .level(10)),
        Skin(id: "neon", name: L("Néon"), rarity: .epique, bar: Color(hex: 0x3CE6FF), plate: (Color(hex: 0xB6FF5C), Color(hex: 0x3CE6FF)), inner: Color(hex: 0xFF375F), need: .records(10)),
        Skin(id: "marbre", name: L("Marbre"), rarity: .epique, bar: Color(hex: 0xD8D3CA), plate: (Color.white, Color(hex: 0xBDB5A8)), inner: Color(hex: 0x8F877A), need: .perfect(20)),
        Skin(id: "or", name: L("Or 24 carats"), rarity: .legendaire, bar: Color(hex: 0xE3B530), plate: (Color(hex: 0xFFE89A), Color(hex: 0xB8860B)), inner: Color(hex: 0x7A5600), need: .levelRecords(15, 3)),
        Skin(id: "volcan", name: L("Volcan"), rarity: .legendaire, bar: Color(hex: 0x3A3A3C), plate: (Color(hex: 0xFFB347), Color(hex: 0xD7263D)), inner: Color(hex: 0x2A0A0A), need: .jours(182)),
        Skin(id: "aurore", name: L("Aurore"), rarity: .mythique, bar: Color(hex: 0xE8E8F0), plate: (Color(hex: 0xFF9AD5), Color(hex: 0x9AE6FF)), inner: Color(hex: 0xC6A8FF), need: .jours(364))
    ]

    static func get(_ id: String) -> Skin { all.first { $0.id == id } ?? all[0] }

    static func unlocked(_ id: String, _ p: Progression) -> Bool {
        let s = get(id)
        return s.progress(p).allSatisfy { $0.1 >= $0.2 }
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
}
