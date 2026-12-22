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

enum P {
    static let names: [String: String] = [
        "devInc": L("Développé incliné haltères"), "pouHaut": L("Poulie haut du dos"), "devMach": L("Développé machine"),
        "rowing": L("Rowing haut du dos"), "poulPecs": L("Écarté à la poulie haute"), "biceps": L("Biceps"),
        "elevLat": L("Élévation latérale 1 bras"), "triceps": L("Triceps"), "poulAbdos": L("Poulie abdos"),
        "releves": L("Relevés de jambes"), "shrugs": L("Shrugs"), "machAbdos": L("Machine abdos"), "squat": L("Squat"),
        "legExt": L("Leg extension"), "legCurl": L("Leg curl"), "poulFess": L("Poulie fessiers"), "mollets": L("Mollets"),
        "basDos": L("Bas du dos"), "devEp": L("Développé épaules assis aux haltères"), "machEp": L("Machine épaules coude plié"),
        "facePull": L("Face pull"), "rdl": L("Soulevé de terre roumain"), "presse": L("Presse à cuisses"),
        "hipThrust": L("Hip thrust"), "avantBras": L("Avant-bras"),
        "relevesPointes": L("Relevés de pointes"), "adduct": L("Adducteurs (machine ou poulie)"), "rotPoulie": L("Rotation à la poulie"),
        "tirageHoriz": L("Tirage horizontal assis à la poulie"), "tirageVertSerre": L("Tirage vertical prise serrée"),
        "curlBarre": L("Curl biceps à la barre"), "curlMarteau": L("Curl marteau aux haltères"),
        "tricepsPronation": L("Triceps poulie, paumes vers le bas"), "tricepsSupination": L("Triceps poulie, paumes vers le haut"),
        "elevLatHalt": L("Élévations latérales aux haltères"), "rotPoulieBasse": L("Rotation du buste, poulie basse"),
        "shrugsBarre": L("Haussements d'épaules à la barre"), "superSquat": L("Super squat (machine guidée)"),
        "fentesHack": L("Fentes alternées au hack squat"), "molletsSuperSquat": L("Mollets debout au super squat"),
        "abduct": L("Abducteurs (machine)"), "vLateral": L("Flexions latérales au banc à 45°"),
        "velo": L("Vélo")
    ]
    /// Exercices de cardio : pas de charge, pas de volume musculaire ; comptés pour valider une séance à partir du rang Régulier
    static let cardioEx: Set<String> = ["velo"]
    /// Exercices créés par l'utilisateur (identifiant → nom), tenus à jour par le Store.
    static var custom: [String: String] = [:]
    /// Programme en cours (modifiable), tenu à jour par le Store.
    static var program: [Day] = defaultDays

    static let defaults: [String: Double] = [
        "devInc": 20, "pouHaut": 45, "devMach": 40, "rowing": 25, "poulPecs": 7.5, "biceps": 20, "elevLat": 8,
        "triceps": 12, "poulAbdos": 12, "machAbdos": 15, "squat": 60, "legExt": 50, "poulFess": 8, "basDos": 25,
        "machEp": 8, "avantBras": 10, "adduct": 20, "rotPoulie": 10,
        "tirageHoriz": 40, "tirageVertSerre": 40, "curlBarre": 20, "curlMarteau": 10, "tricepsPronation": 15,
        "tricepsSupination": 10, "elevLatHalt": 6, "rotPoulieBasse": 10, "shrugsBarre": 40, "superSquat": 40,
        "fentesHack": 20, "molletsSuperSquat": 40, "abduct": 30, "vLateral": 5
    ]
    /// Exercices faits un côté à la fois ; ceux de l'utilisateur sont tenus à jour par le Store
    static let uni: Set<String> = ["elevLat", "poulFess", "fentesHack", "rotPoulie", "rotPoulieBasse", "vLateral"]
    static var uniCustom: Set<String> = []
    static func unCote(_ x: String) -> Bool { uni.contains(x) || uniCustom.contains(x) }
    /// Exercices durs à un côté : en 3/7, le repos s'allonge avec les séries (après 3, 4, 5 et 6 répétitions) ; 15 s sinon
    static let reposCroissant: Set<String> = ["fentesHack"]
    /// « la jambe gauche », « le bras droit »… : ce que la voix annonce
    static func membre(_ x: String, _ c: Cote) -> String {
        switch x {
        case "fentesHack", "poulFess": return c == .gauche ? L("la jambe gauche") : L("la jambe droite")
        case "elevLat": return c == .gauche ? L("le bras gauche") : L("le bras droit")
        default: return c == .gauche ? L("le côté gauche") : L("le côté droit")
        }
    }
    static func changeDe(_ x: String) -> String {
        switch x {
        case "fentesHack", "poulFess": return L("Change de jambe")
        case "elevLat": return L("Change de bras")
        default: return L("Change de côté")
        }
    }
    static let bigSteps: Set<String> = ["squat", "rdl", "presse", "legExt", "legCurl", "hipThrust", "superSquat", "fentesHack", "molletsSuperSquat", "shrugsBarre"]

    /// Groupes musculaires de la bibliothèque d'exercices.
    static let groups: [(name: String, ex: [String])] = [
        (L("Pecs"), ["devInc", "devMach", "poulPecs"]),
        (L("Dos"), ["pouHaut", "tirageVertSerre", "rowing", "tirageHoriz", "facePull", "basDos", "shrugs", "shrugsBarre"]),
        (L("Épaules"), ["devEp", "machEp", "elevLat", "elevLatHalt"]),
        (L("Bras"), ["biceps", "curlBarre", "curlMarteau", "triceps", "tricepsPronation", "tricepsSupination", "avantBras"]),
        (L("Jambes"), ["squat", "superSquat", "fentesHack", "presse", "legExt", "legCurl", "rdl", "hipThrust", "poulFess", "adduct", "abduct", "mollets", "molletsSuperSquat", "relevesPointes"]),
        (L("Abdos"), ["poulAbdos", "releves", "machAbdos", "rotPoulie", "rotPoulieBasse", "vLateral"]),
        (L("Cardio"), ["velo"])
    ]

    static func validId(_ x: String) -> Bool {
        !x.isEmpty && x.count <= 40 && x.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
    }
    static func known(_ x: String) -> Bool { names[x] != nil || custom[x] != nil }
    static func name(_ x: String) -> String { names[x] ?? custom[x] ?? x }
    /// Choix « Vélo fractionné » de la bibliothèque (pas un exercice : il crée une étape de vélo fractionné)
    static let veloF = "veloFractionne"
    /// Nom affiché selon le format : le vélo dit son type
    static func name(_ x: String, fmt: String) -> String {
        guard cardioEx.contains(x) || x == veloF else { return name(x) }
        return fmt == "cardioF" || x == veloF ? L("Vélo fractionné") : L("Vélo tranquille")
    }
    static func step(_ x: String) -> Double { bigSteps.contains(x) ? 5 : 2.5 }

    /// Icône SF Symbols propre à chaque famille d'exercices.
    static func icon(_ x: String) -> String {
        switch x {
        case "devInc", "devMach": return "dumbbell.fill"
        case "poulPecs": return "figure.arms.open"
        case "pouHaut", "rowing", "facePull", "tirageHoriz", "tirageVertSerre": return "figure.rower"
        case "basDos", "rdl", "hipThrust", "poulFess": return "figure.flexibility"
        case "shrugs", "shrugsBarre", "devEp", "machEp", "elevLat", "elevLatHalt": return "figure.cross.training"
        case "biceps", "curlBarre", "curlMarteau", "triceps", "tricepsPronation", "tricepsSupination", "avantBras": return "figure.strengthtraining.functional"
        case "squat", "superSquat", "fentesHack", "presse", "legExt", "legCurl", "mollets", "molletsSuperSquat", "adduct", "abduct", "relevesPointes": return "figure.strengthtraining.traditional"
        case "poulAbdos", "releves", "machAbdos", "rotPoulie", "rotPoulieBasse", "vLateral": return "figure.core.training"
        case "velo", veloF: return "figure.indoor.cycle"
        default: return "dumbbell"
        }
    }

    /// Programme Haut / Bas (2.7.0) : séance du haut 2 fois par semaine (lundi, jeudi), séance du bas 2 fois (mardi, samedi).
    /// Force en premier mouvement de base, le reste en 3/7 (masse) ; semaine A : haut lourd (4×5), bas en volume (4×8) ;
    /// semaine B : l'inverse, et le hip thrust remplace le soulevé de terre roumain.
    /// Chaque appel crée des étapes neuves (identifiants distincts pour lundi et jeudi, mardi et samedi)
    /// Cardio en fin de séance du haut : vélo 20 min, à allure tranquille (Haut A) ou en fractionné (Haut B)
    static func upperPlan(fractionne: Bool = false) -> [Block] { [
        Block(kind: .heavy, ex: ["devInc", "tirageHoriz"]),
        Block(kind: .k37, ex: ["poulPecs", "curlBarre"]),
        Block(kind: .k37, ex: ["tirageVertSerre", "curlMarteau"]),
        Block(kind: .k37, ex: ["elevLatHalt", "tricepsPronation"]),
        // Arrière d'épaule et obliques
        Block(kind: .classic, ex: ["facePull", "rotPoulieBasse"], sets: 3, reps: "12-15", rest: 60, sw: 15),
        cardio(fractionne: fractionne)
    ] }
    /// Étape ajoutée depuis la bibliothèque : un vélo devient une étape de cardio (minuteur, sans charge), jamais une étape 3/7
    static func newStep(_ x: String, only: String?) -> Block {
        var b = cardioEx.contains(x) || x == veloF ? cardio(fractionne: x == veloF) : Block(kind: .k37, ex: [x])
        b.only = only
        return b
    }
    static func cardio(fractionne: Bool) -> Block {
        Block(kind: .cardio, ex: ["velo"], sets: 1, reps: fractionne ? "fractionne" : "20", rest: 60, sw: 15)
    }
    static func lowerPlan() -> [Block] { [
        // Épaules et triceps en début de séance du bas
        Block(kind: .k37, ex: ["devEp", "tricepsSupination"]),
        Block(kind: .heavy, ex: ["superSquat"]),
        Block(kind: .k37, ex: ["fentesHack", "molletsSuperSquat"]),
        Block(kind: .k37, ex: ["legExt", "legCurl"]),
        // Ischios et grand fessier : soulevé de terre roumain en semaine A, hip thrust en semaine B
        Block(kind: .k37, ex: ["rdl", "shrugsBarre"], week: "A"),
        Block(kind: .k37, ex: ["hipThrust", "shrugsBarre"], week: "B"),
        Block(kind: .k37, ex: ["adduct", "abduct"]),
        // Jambier antérieur, grand droit et obliques ; les lombaires sont travaillées en soutien (soulevé de terre roumain, squats)
        Block(kind: .classic, ex: ["relevesPointes", "vLateral"], sets: 3, reps: "15-20", rest: 45, sw: 15)
    ] }
    static let defaultDays: [Day] = [
        Day(id: "lun", name: "Lundi", short: "Lun", title: "Haut A", upper: true, plan: upperPlan()),
        Day(id: "mar", name: "Mardi", short: "Mar", title: "Bas A", upper: false, plan: lowerPlan()),
        Day(id: "jeu", name: "Jeudi", short: "Jeu", title: "Haut B", upper: true, plan: upperPlan(fractionne: true)),
        Day(id: "sam", name: "Samedi", short: "Sam", title: "Bas B", upper: false, plan: lowerPlan())
    ]

    static var days: [Day] { program }
    static func day(_ id: String) -> Day { days.first { $0.id == id } ?? days.first ?? defaultDays[0] }

    static func fmt(_ b: Block, upper: Bool, week: String) -> String {
        switch b.kind {
        case .heavy: return (week == "A") == upper ? "4×5" : "4×8"
        case .k37: return "37"
        case .classic: return "cl"
        case .cardio: return b.fractionne ? "cardioF" : "cardio"
        }
    }

    static func fmtLabel(_ f: String) -> String {
        switch f {
        case "37": return "3/7"
        case "cl": return L("classique")
        case "cardio", "cardioF": return L("cardio")
        default: return L("Force ") + f
        }
    }

    static func minutes(_ b: Block) -> Double {
        switch b.kind {
        case .k37:
            // Un côté à la fois : deux fois plus de séries ; repos plus longs pour les exercices durs
            let cotes = b.ex.reduce(0.0) { $0 + (reposCroissant.contains($1) ? 3.5 : unCote($1) ? 2.5 : 0) }
            return (b.ex.count > 1 ? 10.5 : 7) + cotes
        case .heavy:
            return b.ex.count > 1 ? 14 : (["squat", "superSquat"].contains(b.ex.first ?? "") ? 15 : 14)
        case .classic:
            let cotes = b.ex.contains(where: unCote) ? 1.5 : 0
            if b.ex.count > 1 { return (b.ex.contains("shrugs") ? 7 : 8) + cotes }
            return (b.rest >= 120 ? 8 : 5) + cotes
        // Vélo tranquille : durée choisie (`reps`, en minutes) ; fractionné : 4 + 2 × répétitions + 4
        case .cardio: return b.fractionne ? Double(8 + 2 * b.intervals) : Double(Int(b.reps) ?? 20)
        }
    }

    static func subtitle(_ b: Block, fmt: String) -> String {
        let m = nf(minutes(b)) + L(" min")
        switch b.kind {
        case .k37: return L("3/7 × 2 cycles · ") + (b.ex.count > 1 ? L("superset") : L("seul")) + " · " + m
        case .heavy: return String(localized: "Force \(fmt) · ") + (b.ex.count > 1 ? L("série par série") : L("repos 2:30")) + " · " + m
        case .classic:
            let r = b.rest >= 120 ? "2:00" : (b.rest >= 90 ? "1:30" : "1:00")
            return String(localized: "\(b.sets) × \(b.reps) · repos \(r) · ") + m
        case .cardio:
            return b.fractionne ? String(localized: "\(b.intervals) × (1 min fort, 1 min facile) · ") + m : m + L(" · allure tranquille")
        }
    }

    static func stepTitle(_ b: Block, index: Int) -> String {
        String(localized: "Étape \(index + 1) · ") + (b.kind == .cardio ? L("Cardio") : b.kind == .heavy ? L("Force") : (b.ex.count > 1 ? L("Superset") : (b.kind == .k37 ? "3/7" : L("Classique"))))
    }

    static func dayMinutes(_ d: Day, week: String) -> Int {
        let blocks = d.blocks(week)
        let warm = Prefs.warmup && blocks.contains { region($0, dayUpper: d.upper) != nil } ? Double(warmAdvice / 60) : 0
        return Int((blocks.reduce(0.0) { $0 + minutes($1) + 1 } + warm).rounded())
    }

    /// Partie du corps d'une étape : « haut » ou « bas » (nil pour une étape d'abdos seule, qui ne déclenche pas d'échauffement)
    static func region(_ b: Block, dayUpper: Bool) -> String? {
        // Le cardio en fin de séance ne déclenche pas d'échauffement
        if b.kind == .cardio { return nil }
        let lower: Set<String> = ["quad", "ischios", "fess_max", "fess_moy", "mollets", "adducteurs", "lombaires", "tibial", "peroniers"]
        let core: Set<String> = ["abdos", "obliques"]
        var up = 0, low = 0
        for x in b.ex {
            guard let m = Anatomy.map[x]?.0 else { if dayUpper { up += 1 } else { low += 1 }; continue }
            if m.allSatisfy({ core.contains($0) }) { continue }
            if m.contains(where: { lower.contains($0) }) { low += 1 } else { up += 1 }
        }
        if up == 0 && low == 0 { return nil }
        return low > up ? "bas" : "haut"
    }

    /// Échauffement libre : un chrono qui monte jusqu'à « Fait », et des conseils (pas de séries imposées)
    static func warmup(region: String) -> [Step] {
        // shortcut: le chrono s'arrête seul au bout d'une heure (téléphone oublié), à revoir si quelqu'un s'échauffe plus longtemps
        [Step(work: false, ex: "", label: region == "bas" ? String(localized: "Échauffement · bas du corps") : String(localized: "Échauffement · haut du corps"),
              secs: 3600, warm: true)]
    }
    /// Durée comptée dans l'estimation de la séance (5 min, bas de la fourchette conseillée 5 à 10 min) et durée minimale pour que l'échauffement soit noté
    static let warmAdvice = 300, warmMin = 180

    /// Conseils d'échauffement : 3 au plus, simples, pour les muscles travaillés dans cette partie de la séance.
    /// `exercises` : exercices de la partie (haut ou bas) ; `first` et `kg` : premier exercice et sa charge, pour les séries d'approche.
    /// `force` : étape de Force, une montée progressive par exercice, en plus des autres conseils
    static func warmupTips(region: String, exercises: [String], first: String?, kg: Double?,
                           force: [(ex: String, kg: Double?)] = []) -> [String] {
        // Familles de muscles, de la plus sollicitée à la moins sollicitée
        let family: [String: String] = ["pec_haut": "pecs", "pec_mil": "pecs", "pec_bas": "pecs",
            "dorsaux": "dos", "traps": "dos", "delt_post": "dos", "infra": "dos",
            "delt_ant": "epaules", "delt_lat": "epaules", "biceps": "bras", "triceps": "bras", "avantbras": "bras",
            "quad": "jambes", "fess_max": "jambes", "fess_moy": "jambes", "adducteurs": "jambes",
            "ischios": "ischios", "lombaires": "ischios", "mollets": "mollets", "tibial": "mollets", "peroniers": "mollets", "abdos": "abdos", "obliques": "abdos"]
        var count: [String: Int] = [:], order: [String] = []
        for x in exercises { for m in Anatomy.map[x]?.0 ?? [] { if let f = family[m] { if count[f] == nil { order.append(f) }; count[f, default: 0] += 1 } } }
        let ranked = order.filter { $0 != "abdos" }.sorted { (count[$0] ?? 0) > (count[$1] ?? 0) }
        let tip: [String: String] = [
            "pecs": String(localized: "Pompes inclinées, 1 × 10"),
            "dos": String(localized: "Tirage à l'élastique vers la poitrine, 1 × 15"),
            "epaules": String(localized: "Élastique : rotations et élévations d'épaules, 1 × 15"),
            "bras": String(localized: "Curls et extensions à l'élastique, 1 × 15"),
            "jambes": String(localized: "Squats au poids du corps, 1 × 15"),
            "ischios": String(localized: "Flexions du buste à vide, dos droit, 1 × 12"),
            "mollets": String(localized: "Montées sur la pointe des pieds, 1 × 20")
        ]
        var t = ranked.compactMap { tip[$0] }
        if t.isEmpty { t = [region == "bas" ? tip["jambes"]! : tip["epaules"]!] }
        // Deux conseils ciblés, puis les séries d'approche sur le premier exercice
        t = Array(t.prefix(first == nil ? 3 : 2))
        func part(_ x: String, _ kg: Double, _ p: Double) -> String { let st = step(x); return nf(max(0, ((kg * p) / st).rounded() * st)) }
        guard force.isEmpty else {
            return t + force.map { e -> String in
                let x = e.ex
                guard let kg = e.kg, kg > 0 else { return String(localized: "\(name(x)) : 3 séries de plus en plus lourdes avant la vraie charge") }
                return String(localized: "\(name(x)), de plus en plus lourd : 10 rép. à ~\(part(x, kg, 0.4)) kg, 6 à ~\(part(x, kg, 0.6)) kg, puis 3 à ~\(part(x, kg, 0.8)) kg")
            }
        }
        if let first, let kg, kg > 0 {
            func r(_ p: Double) -> String { part(first, kg, p) }
            t.append(String(localized: "\(name(first)) : 8 rép. à ~\(r(0.5)) kg, puis 4 à ~\(r(0.7)) kg"))
        } else if let first {
            t.append(String(localized: "\(name(first)) : 2 séries légères avant la vraie"))
        }
        return t
    }

    static func steps(_ b: Block, fmt: String) -> [Step] {
        var s: [Step] = []
        guard let first = b.ex.first else { return s }
        // Un côté à la fois : la série se fait à gauche, puis à droite, sans repos entre les deux
        func w(_ x: String, _ l: String, _ n: Int? = nil) {
            guard unCote(x) else { s.append(Step(work: true, ex: x, label: l, secs: 0, reps: n)); return }
            s.append(Step(work: true, ex: x, label: l + L(" · gauche"), secs: 0, reps: n, cote: .gauche, court: l))
            s.append(Step(work: true, ex: x, label: l + L(" · droite"), secs: 0, reps: n, cote: .droite, court: l))
        }
        func r(_ sec: Int, _ l: String) { s.append(Step(work: false, ex: "", label: l, secs: sec)) }
        func cycle(_ x: String) {
            for (i, n) in [3, 4, 5, 6, 7].enumerated() {
                w(x, unCote(x) ? String(localized: "\(n) rép.") : String(localized: "\(n) répétitions"), n)
                if i < 4 { r(reposCroissant.contains(x) ? 15 + 5 * i : 15, L("Repos")) }
            }
        }
        // Cardio : minuteurs enchaînés (allure tranquille, ou fractionné) ; la fin du dernier valide l'étape
        if b.kind == .cardio {
            // Morceaux minutés : des repos qui portent l'exercice, pour avoir chacun leur case dans la barre
            func seg(_ sec: Int, _ l: String, hard: Bool = false) { s.append(Step(work: false, ex: first, label: l, secs: sec, hard: hard)) }
            if b.fractionne {
                let n = b.intervals
                seg(4 * 60, L("Mise en route"))
                for i in 1...n {
                    seg(60, String(localized: "Fort \(i)/\(n)"), hard: true)
                    seg(60, String(localized: "Facile \(i)/\(n)"))
                }
                seg(4 * 60, L("Retour au calme"))
            } else {
                seg(Int(minutes(b)) * 60, L("Allure tranquille"))
            }
            return s
        }
        if b.kind == .k37 {
            if b.ex.count > 1 {
                let a = first, c = b.ex[1]
                cycle(a); r(30, L("Change de poste")); cycle(c); r(30, L("Change de poste"))
                cycle(a); r(30, L("Change de poste")); cycle(c)
            } else {
                cycle(first); r(150, L("Repos entre les cycles")); cycle(first)
            }
            return s
        }
        let heavy = b.kind == .heavy
        let n = heavy ? 4 : b.sets
        let reps = heavy ? String(fmt.split(separator: "×").last ?? "") : b.reps
        let rest = heavy ? (b.ex.count > 1 ? 90 : 150) : b.rest
        for i in 1...max(n, 1) {
            let lab = String(localized: "Série \(i)/\(n) · \(reps) rép.")
            if b.ex.count > 1 {
                w(first, lab)
                r(heavy ? 90 : b.sw, heavy ? L("Repos") : L("Change de poste"))
                w(b.ex[1], lab)
                if i < n { r(rest, L("Repos")) }
            } else {
                w(first, lab)
                if i < n { r(rest, L("Repos")) }
            }
        }
        return s
    }
}

func nf(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...1))) }
func mmss(_ t: TimeInterval) -> String {
    let s = max(0, Int(t.rounded(.up)))
    let r = s % 60
    return "\(s / 60):" + (r < 10 ? "0" : "") + "\(r)"
}

/// Texte traduit selon la langue du téléphone (français ou anglais)
func L(_ s: String) -> String { NSLocalizedString(s, comment: "") }
