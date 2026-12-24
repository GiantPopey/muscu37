import Foundation

/// Type d'étape : 3/7, Force (lourd, 4×5 ou 4×8), classique ou cardio (minuteur, sans charge).
enum Kind: String, Codable, CaseIterable, Identifiable {
    case k37, heavy, classic, cardio
    var id: String { rawValue }
    var label: String {
        switch self {
        case .k37: return "3/7"
        case .heavy: return L("Force")
        case .classic: return L("Classique")
        case .cardio: return L("Cardio")
        }
    }
}

/// Une étape du programme : un exercice seul ou un superset de deux.
struct Block: Codable, Hashable, Identifiable {
    var id: String = UUID().uuidString
    var kind: Kind
    var ex: [String]
    var sets: Int = 3
    var reps: String = "12"
    var rest: Int = 60
    var sw: Int = 15
    /// nil = toutes les semaines, "A" ou "B" = une semaine sur deux
    var week: String? = nil
    /// Étape ajoutée pour une seule séance : date de cette séance (aaaa-mm-jj)
    var only: String? = nil
    /// Étape du programme remplacée ce jour-là par sa version du jour (exercice retiré ou ajouté pour une séance)
    var sauf: String? = nil
    /// Version du jour : identifiant de l'étape du programme qu'elle remplace
    var base: String? = nil
    /// Cardio en fractionné (sinon allure tranquille) ; `reps` vaut alors « fractionne »
    var fractionne: Bool { kind == .cardio && reps == "fractionne" }
    /// Fractionné : nombre de minutes fortes (6, 8 ou 10) ; rangé dans `sets` (1 = réglage d'origine, 6)
    var intervals: Int { max(sets, 6) }

    init(id: String = UUID().uuidString, kind: Kind, ex: [String], sets: Int = 3, reps: String = "12",
         rest: Int = 60, sw: Int = 15, week: String? = nil, only: String? = nil) {
        self.id = id; self.kind = kind; self.ex = ex; self.sets = sets; self.reps = reps
        self.rest = rest; self.sw = sw; self.week = week; self.only = only
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? UUID().uuidString
        kind = (try? c.decode(Kind.self, forKey: .kind)) ?? .k37
        ex = ((try? c.decode([String].self, forKey: .ex)) ?? []).filter(P.validId).prefix(2).map { $0 }
        sets = min(max((try? c.decode(Int.self, forKey: .sets)) ?? 3, 1), 10)
        reps = String(((try? c.decode(String.self, forKey: .reps)) ?? "12").prefix(10))
        rest = min(max((try? c.decode(Int.self, forKey: .rest)) ?? 60, 10), 600)
        sw = min(max((try? c.decode(Int.self, forKey: .sw)) ?? 15, 5), 120)
        let w = try? c.decode(String.self, forKey: .week)
        week = (w == "A" || w == "B") ? w : nil
        only = (try? c.decode(String.self, forKey: .only)).flatMap { Store.validDate($0) ? $0 : nil }
        sauf = (try? c.decode(String.self, forKey: .sauf)).flatMap { Store.validDate($0) ? $0 : nil }
        base = (try? c.decode(String.self, forKey: .base)).map { String($0.prefix(40)) }
    }
}

enum Cote: Hashable { case gauche, droite }

struct Step: Hashable {
    var work: Bool
    var ex: String
    var label: String
    var secs: Int
    /// Fait partie de l'échauffement (ne compte ni dans les résultats ni dans les récompenses)
    var warm: Bool = false
    /// Charge conseillée pour une série d'approche
    var kg: Double? = nil
    /// Cardio : minute forte du fractionné
    var hard: Bool = false
    /// Série 3/7 : nombre de répétitions (séries automatiques)
    var reps: Int? = nil
    /// Exercice fait un côté à la fois : côté de cette série, et son texte sans le côté (affiché à part, en couleur)
    var cote: Cote? = nil
    var court: String? = nil
    /// Morceau minuté d'une étape de cardio (un repos qui porte l'exercice)
    var isSegment: Bool { !work && !ex.isEmpty }
}

struct Day: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var short: String
    var title: String
    var upper: Bool
    var plan: [Block]
    /// Noms affichés, traduits (les noms enregistrés restent en français)
    var nameL: String { L(name) }
    var shortL: String { L(short) }
    var titleL: String { L(title) }
    /// Étapes d'une séance : celles du programme et celles ajoutées pour cette séance seulement.
    /// Sans date : la séance en cours, datée du jour où elle a commencé (même si elle passe minuit).
    func blocks(_ week: String, on date: String? = nil) -> [Block] {
        let d = date ?? Store.shared.draftDate(id, week)
        return plan.filter { ($0.week == nil || $0.week == week) && ($0.only == nil || $0.only == d) && $0.sauf != d && !$0.ex.isEmpty }
    }
}

/// Retirer ou ajouter un exercice, pour une séance (`jour`) ou dans le programme (`jour` nil).
/// Pour une séance : l'étape du programme est masquée ce jour-là et remplacée, à la même place, par sa version du jour.
enum Edition {
    static let maxEx = 2

    /// Version du jour de l'étape `i` (créée au besoin) : son index
    static func duJour(_ plan: inout [Block], _ i: Int, _ d: String) -> Int {
        if plan[i].only == d { return i }
        if let j = plan.firstIndex(where: { $0.base == plan[i].id && $0.only == d }) { return j }
        var c = plan[i]
        c.id = UUID().uuidString; c.only = d; c.base = plan[i].id; c.sauf = nil
        plan[i].sauf = d
        plan.insert(c, at: i + 1)
        return i + 1
    }

    /// L'étape et ses autres versions (programme et jour), pour une modification « dans le programme »
    private static func famille(_ plan: [Block], _ i: Int) -> [Int] {
        let racine = plan[i].base ?? plan[i].id
        return plan.indices.filter { plan[$0].id == racine || plan[$0].base == racine }
    }

    static func retirer(_ x: String, de id: String, _ plan: inout [Block], jour d: String?) {
        guard let i = plan.firstIndex(where: { $0.id == id }) else { return }
        if let d { let j = duJour(&plan, i, d); plan[j].ex.removeAll { $0 == x }; return }
        for k in famille(plan, i) { plan[k].ex.removeAll { $0 == x } }
    }

    static func ajouter(_ x: String, a id: String, _ plan: inout [Block], jour d: String?) {
        guard let i = plan.firstIndex(where: { $0.id == id }) else { return }
        let cibles = d.map { [duJour(&plan, i, $0)] } ?? famille(plan, i)
        for k in cibles where plan[k].ex.count < maxEx && !plan[k].ex.contains(x) { plan[k].ex.append(x) }
    }

    /// Annule les changements du jour : la version du jour disparaît, l'étape du programme revient
    static func remettre(_ id: String, _ plan: inout [Block]) {
        guard let b = plan.first(where: { $0.id == id }), let racine = b.base else { return }
        plan.removeAll { $0.id == id }
        if let i = plan.firstIndex(where: { $0.id == racine }) { plan[i].sauf = nil }
    }

    /// Exercice ajouté pour la séance du jour seulement (absent de l'étape du programme) : le retirer « dans le programme » n'a pas de sens
    static func duJourSeulement(_ x: String, _ b: Block, _ plan: [Block]) -> Bool {
        guard b.only != nil else { return false }
        return !(plan.first { $0.id == b.base }?.ex.contains(x) ?? false)
    }

    /// Exercices de l'étape du programme absents de sa version du jour
    static func retires(_ b: Block, _ plan: [Block]) -> [String] {
        guard let r = b.base, let o = plan.first(where: { $0.id == r }) else { return [] }
        return o.ex.filter { !b.ex.contains($0) }
    }

    /// Enregistrement : une étape vide disparaît, sauf une version du jour vidée (l'étape est retirée ce jour-là seulement)
    static func nettoyer(_ plan: [Block], avant d: String) -> [Block] {
        var p = plan.filter { !($0.ex.isEmpty && $0.base == nil) && ($0.only.map { $0 >= d } ?? true) }
        for k in p.indices where (p[k].sauf ?? d) < d { p[k].sauf = nil }
        return p
    }
}
