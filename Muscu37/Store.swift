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

struct Profile: Codable, Hashable {
    var name: String = ""
    var hasPhoto: Bool = false
    /// "h" ou "f" : planche anatomique affichée
    var sex: String? = nil
}

struct DataFile: Codable {
    var logs: [LogItem] = []
    var weights: [Weigh] = []
    var flip: Bool = false
    var drafts: [String: Draft] = [:]
    var coach: CoachSave? = nil
    var rappels: [Rappel] = []
    var program: [Day]? = nil
    var customEx: [String: String] = [:]
    var profile = Profile()
    var skin: String = "acier"
    var seenLevel: Int = 0
    var pauseUntil: Date? = nil
    /// Périodes d'absence (vacances, blessure) : pas de relance, rappel la veille pour confirmer
    var absences: [Absence] = []
    /// Semaine A/B du cycle en cours (change quand les séances du programme sont toutes faites)
    var cycleWeek: String? = nil
    /// Jour où l'app a déjà demandé comment reprendre après une pause
    var pauseAsked: String? = nil
    var ramps: [String: Ramp] = [:]
    /// Séance clôturée automatiquement dont le résumé reste à montrer
    var summary: String? = nil
    /// Glaçons achetés avec des XP (date d'achat)
    var achatsGlacons: [Date] = []
    /// Semaines de décharge acceptées (lundi « aaaa-mm-jj »)
    var decharges: [String] = []
    /// Étape cardio déjà ajoutée au programme modifié (2.9.0), une seule fois : on ne la remet pas si elle est retirée
    var cardioAjoute = false
    /// Tempo appris des séries automatiques : rempli seulement dans les copies (dans l'app, il vit dans UserDefaults)
    var tempo: [String: [Double]]? = nil
    /// Réglages de l'app : remplis seulement dans les copies (dans l'app, ils vivent dans UserDefaults)
    var reglages: [String: Reglages.Valeur]? = nil
    /// Dernière séance abandonnée, restaurable 24 h
    var abandon: Abandon? = nil
    /// Exercices de l'utilisateur faits un côté à la fois
    var uniEx: [String] = []

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        logs = (try? c.decode([LogItem].self, forKey: .logs)) ?? []
        weights = (try? c.decode([Weigh].self, forKey: .weights)) ?? []
        flip = (try? c.decode(Bool.self, forKey: .flip)) ?? false
        drafts = (try? c.decode([String: Draft].self, forKey: .drafts)) ?? [:]
        coach = try? c.decode(CoachSave.self, forKey: .coach)
        rappels = ((try? c.decode([Rappel].self, forKey: .rappels)) ?? []).map(\.sanitized)
        customEx = Store.cleanCustom((try? c.decode([String: String].self, forKey: .customEx)) ?? [:])
        program = try? c.decode([Day].self, forKey: .program)
        profile = (try? c.decode(Profile.self, forKey: .profile)) ?? Profile()
        skin = (try? c.decode(String.self, forKey: .skin)) ?? "acier"
        seenLevel = (try? c.decode(Int.self, forKey: .seenLevel)) ?? 0
        pauseUntil = try? c.decode(Date.self, forKey: .pauseUntil)
        absences = (try? c.decode([Absence].self, forKey: .absences)) ?? []
        // Ancienne « pause jusqu'au » : devient une absence à partir d'aujourd'hui
        if absences.isEmpty, let p = pauseUntil, p > Date() {
            absences = [Absence(start: D.string(Date()), end: D.string(p), kind: "vacances")]
            pauseUntil = nil
        }
        let cw = try? c.decode(String.self, forKey: .cycleWeek)
        cycleWeek = (cw == "A" || cw == "B") ? cw : nil
        pauseAsked = try? c.decode(String.self, forKey: .pauseAsked)
        ramps = (try? c.decode([String: Ramp].self, forKey: .ramps)) ?? [:]
        summary = try? c.decode(String.self, forKey: .summary)
        achatsGlacons = (try? c.decode([Date].self, forKey: .achatsGlacons)) ?? []
        decharges = ((try? c.decode([String].self, forKey: .decharges)) ?? []).filter { $0.count == 10 }
        cardioAjoute = (try? c.decode(Bool.self, forKey: .cardioAjoute)) ?? false
        tempo = (try? c.decode([String: [Double]].self, forKey: .tempo)).map(Tempo.nettoyer)
        reglages = (try? c.decode([String: Reglages.Valeur].self, forKey: .reglages)).map(Reglages.nettoyer)
        abandon = try? c.decode(Abandon.self, forKey: .abandon)
        uniEx = (try? c.decode([String].self, forKey: .uniEx)) ?? []
    }
}

/// Période d'absence (dates « aaaa-mm-jj », fin comprise)
struct Absence: Codable, Identifiable, Hashable {
    var id = UUID().uuidString
    var start: String
    var end: String
    /// "vacances" ou "blessure"
    var kind: String
    func contains(_ d: String) -> Bool { d >= start && d <= end }
}

/// Familles de données, à cocher pour réinitialiser ou exporter
enum DataPart: String, CaseIterable, Identifiable {
    case seances, enCours, pesees, programme, rappels, absences, profil, reglages
    var id: String { rawValue }
    static let exportable: [DataPart] = [.seances, .pesees, .programme, .absences, .reglages]
    /// Précision sous le titre
    var detail: String? {
        switch self {
        case .seances: return String(localized: "Tempo, glaçons et décharges compris")
        case .reglages: return String(localized: "Sons, relances, séries auto…")
        default: return nil
        }
    }
    var title: String {
        switch self {
        case .seances: return String(localized: "Séances, charges et XP")
        case .enCours: return String(localized: "Séance en cours")
        case .pesees: return String(localized: "Pesées saisies dans l'app")
        case .programme: return String(localized: "Programme modifié")
        case .rappels: return String(localized: "Rappels")
        case .absences: return String(localized: "Vacances et blessures")
        case .profil: return String(localized: "Profil, photo et barre")
        case .reglages: return String(localized: "Réglages")
        }
    }
    var icon: String {
        switch self {
        case .seances: return "dumbbell.fill"
        case .enCours: return "timer"
        case .pesees: return "scalemass.fill"
        case .programme: return "square.and.pencil"
        case .rappels: return "bell.fill"
        case .absences: return "beach.umbrella.fill"
        case .profil: return "person.crop.circle.fill"
        case .reglages: return "gearshape.fill"
        }
    }
}

struct ExportFile: Codable {
    var v: Int?
    var logs: [LogItem]?
    var weights: [Weigh]?
    var customEx: [String: String]?
    var program: [Day]?
    var absences: [Absence]?
    var tempo: [String: [Double]]?
    var reglages: [String: Reglages.Valeur]?
    /// Avec les séances : glaçons achetés, décharges acceptées, remontées de charge
    var achatsGlacons: [Date]?
    var decharges: [String]?
    var ramps: [String: Ramp]?
    /// Avec le programme : exercices créés, faits un côté à la fois
    var uniEx: [String]?
}

struct WeekPoint: Identifiable {
    var id: Date { date }
    var date: Date
    var kg: Double
}

enum D {
    static let f: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    static func date(_ s: String) -> Date { f.date(from: s) ?? Date() }
    static func string(_ d: Date) -> String { f.string(from: d) }
    static func label(_ s: String) -> String {
        date(s).formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }
}

/// Suggestion de charge pour la prochaine séance.
struct Advice: Identifiable, Hashable {
    var id: String { key }
    var key: String
    var ex: String
    var fmt: String
    var from: Double
    var to: Double
    var reason: String
    var feels: [Int?]
}

@Observable
final class Store {
    static let shared = Store()

    var data = DataFile()
    @ObservationIgnored private let dir: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    private var url: URL { dir.appendingPathComponent("muscu37.json") }
    var photoURL: URL { dir.appendingPathComponent("profil.jpg") }
    /// Photo d'origine (pour recadrer plus tard)
    var photoOriginalURL: URL { dir.appendingPathComponent("profil-origine.jpg") }

    static var isUITest: Bool { ProcessInfo.processInfo.arguments.contains("-uitest") }

    init() {
        if Store.isUITest {
            UserDefaults.standard.set(true, forKey: "sound")
            UserDefaults.standard.set(true, forKey: "haptics")
            UserDefaults.standard.set(ProcessInfo.processInfo.arguments.contains("-warmup"), forKey: "warmup")
            UserDefaults.standard.set(true, forKey: "memoHintSeen")
            // Séries automatiques : activées par « -auto37 », tempo jamais appris (série d'étalonnage proposée)
            UserDefaults.standard.set(ProcessInfo.processInfo.arguments.contains("-auto37"), forKey: "auto37")
            UserDefaults.standard.removeObject(forKey: "tempo37")
            UserDefaults.standard.removeObject(forKey: "tempoAdj")
            // Tempo déjà appris pour quelques exercices (parcours « Réinitialiser le tempo d'un exercice »)
            if ProcessInfo.processInfo.arguments.contains("-tempo-test") {
                Tempo.remplacer(["poulPecs": [3.4], "curlBarre": [3.1], "legExt": [3.9]])
            }
            data.profile.name = "Yen"
            // Test de fluidité des Rangs avec tous les rangs débloqués (images en couleur, animation du rang en cours)
            if ProcessInfo.processInfo.arguments.contains("-rangs-debloques") { data.logs = Store.seancesDeTest(jours: 1150) }
            // Photo de profil de test (dégradé), pour le parcours « Recadrer »
            if ProcessInfo.processInfo.arguments.contains("-photo") {
                let img = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 800)).jpegData(withCompressionQuality: 0.8) { c in
                    UIColor.systemTeal.setFill(); c.fill(CGRect(x: 0, y: 0, width: 600, height: 800))
                    UIColor.systemPink.setFill(); c.cgContext.fillEllipse(in: CGRect(x: 150, y: 200, width: 300, height: 300))
                }
                try? img.write(to: photoOriginalURL)
                try? img.write(to: photoURL)
                data.profile.hasPhoto = true
            }
            // Parcours de la flamme : séances tous les 2 jours, jusqu'à avant-hier (allumée), puis un trou (en danger),
            // ou un plus grand trou avec un glaçon acheté (glacée). Dates relatives à aujourd'hui : index i = 30 - i jours avant.
            let args = ProcessInfo.processInfo.arguments
            if let cas = ["-flamme-allumee", "-flamme-danger", "-flamme-glacee", "-flamme-une"].first(where: args.contains) {
                let garde: (Int) -> Bool
                if cas == "-flamme-allumee" { garde = { $0 % 2 == 0 } }
                else if cas == "-flamme-danger" { garde = { ($0 % 2 == 0 && $0 >= 8) || $0 == 4 } }
                else if cas == "-flamme-une" { garde = { $0 == 2 } }
                else { garde = { ($0 % 2 == 0 && $0 >= 12) || $0 == 8 } }
                data.logs = Store.seancesDeTest(jours: 30).enumerated().filter { garde(30 - $0.offset) }.map(\.element)
                if cas == "-flamme-glacee" { data.achatsGlacons = [Date().addingTimeInterval(-20 * 86_400)] }
                // Dernière séance il y a plus de 7 jours (glacée) : pas de feuille « Retour après une pause » par-dessus
                data.pauseAsked = Store.today()
            }
            // Parcours du vélo : chaque jour = seulement le vélo fractionné
            if ProcessInfo.processInfo.arguments.contains("-velo") {
                data.program = P.defaultDays.map { var d = $0; d.plan = [P.cardio(fractionne: true)]; return d }
                data.cardioAjoute = true
            }
            // Captures des écrans rares : retour après une pause, séance continuée sans l'appli, charges à revoir
            if args.contains("-retour") { data.logs = Array(Store.seancesDeTest(jours: 30).prefix(6)) }
            if args.contains("-charges") || args.contains("-rattrapage") {
                let b = P.defaultDays[0].blocks("A")[0], f = P.fmt(b, upper: true, week: "A"), t = Date().addingTimeInterval(-3600)
                data.cycleWeek = "A"
                if args.contains("-charges") {
                    data.logs = [LogItem(id: "test-charges", date: D.string(t.addingTimeInterval(-2 * 86_400)), day: "sam", week: "B",
                                         entries: b.ex.map { Entry(ex: $0, fmt: f, kg: 40, ok: true, step: 0, res: "ok", feel: 0) })]
                } else {
                    var d = Draft()
                    d.started = t; d.touche = t
                    for x in b.ex { d.res[x + "|" + f] = ExRes(state: "ok") }
                    data.drafts[Store.today() + "lunA"] = d
                }
            }
            save()
        } else {
            load()
        }
        applyProgram()
        closeStaleDrafts()
    }

    func load() {
        if let d = try? Data(contentsOf: url), let f = try? JSONDecoder().decode(DataFile.self, from: d) {
            data = f
        }
    }

    func save() {
        sealXP()
        if let d = try? JSONEncoder().encode(data) {
            // Chiffré par iOS ; lisible par l'app une fois le téléphone déverrouillé après démarrage,
            // pour que le coach puisse enregistrer sa position même si l'écran se verrouille.
            try? d.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }

    // MARK: Programme modifiable

    func applyProgram() {
        P.custom = data.customEx
        P.uniCustom = Set(data.uniEx).intersection(data.customEx.keys)
        // 2.9.0 : programme modifié avant l'arrivée du cardio : on ajoute une fois le vélo en fin de Haut A et Haut B
        if !data.cardioAjoute {
            data.cardioAjoute = true
            if var prog = data.program {
                for i in prog.indices where ["lun", "jeu"].contains(prog[i].id) && !prog[i].plan.contains(where: { $0.kind == .cardio }) {
                    prog[i].plan.append(P.cardio(fractionne: prog[i].id == "jeu"))
                }
                data.program = prog
            }
        }
        let p = (data.program ?? P.defaultDays).filter { d in P.defaultDays.contains { $0.id == d.id } }
        P.program = p.count == P.defaultDays.count ? p : P.defaultDays
    }

    var program: [Day] { P.program }

    func setProgram(_ days: [Day]) {
        data.program = days
        applyProgram()
        save()
    }

    /// Retirer, ajouter ou remettre un exercice depuis Aujourd'hui (même règle que l'éditeur de programme)
    func editer(_ dayId: String, week: String, _ f: (inout [Block], String) -> Void) {
        var days = program
        guard let i = days.firstIndex(where: { $0.id == dayId }) else { return }
        let d = draftDate(dayId, week)
        f(&days[i].plan, d)
        days[i].plan = Edition.nettoyer(days[i].plan, avant: d)
        setProgram(days)
    }

    func resetProgram() {
        data.program = nil
        applyProgram()
        save()
    }

    @discardableResult
    func addCustom(_ name: String, unCote: Bool = false) -> String? {
        let n = Store.cleanText(name)
        guard !n.isEmpty, n.count <= 40, data.customEx.count < 200 else { return nil }
        let id = "c_" + String(UUID().uuidString.prefix(8))
        data.customEx[id] = n
        if unCote { data.uniEx.append(id) }
        applyProgram()
        save()
        return id
    }

    /// Séances parfaites fictives, une par jour, charges en hausse (tests uniquement)
    static func seancesDeTest(jours: Int) -> [LogItem] {
        let ex = Array(Set(P.defaultDays.flatMap { $0.plan.flatMap(\.ex) })).sorted().prefix(8)
        return (0..<jours).map { i in
            let date = D.string(Calendar.current.date(byAdding: .day, value: i - jours, to: Date()) ?? Date())
            let day = P.defaultDays[i % P.defaultDays.count].id
            let entries = ex.enumerated().map { k, x in Entry(ex: x, fmt: "cl", kg: Double(20 + i), ok: true, step: k, res: "ok") }
            return LogItem(id: date + "-" + day, date: date, day: day, week: i % 14 < 7 ? "A" : "B", entries: entries)
        }
    }

    static func cleanCustom(_ m: [String: String]) -> [String: String] {
        var out: [String: String] = [:]
        for (k, v) in m.prefix(200) where P.validId(k) && k.hasPrefix("c_") {
            let n = cleanText(v, max: 40)
            if !n.isEmpty { out[k] = n }
        }
        return out
    }

    /// Texte saisi ou importé : sans caractères de contrôle ni d'inversion du sens d'écriture,
    /// limité à `max` caractères visibles (un émoji n'est jamais coupé en deux). Même règle que la version web.
    static func cleanText(_ s: String, max: Int = .max) -> String {
        let kept = s.unicodeScalars.filter { u in
            let v = u.value
            return !(v < 0x20 || (0x7F...0x9F).contains(v) || v == 0x200E || v == 0x200F || (0x202A...0x202E).contains(v)
                     || (0x2066...0x2069).contains(v) || v == 0xFEFF || (0xFFF9...0xFFFB).contains(v))
        }
        var view = String.UnicodeScalarView()
        view.append(contentsOf: kept)
        let t = String(view).trimmingCharacters(in: .whitespacesAndNewlines)
        return t.count > max ? String(t.prefix(max)).trimmingCharacters(in: .whitespacesAndNewlines) : t
    }

    // MARK: Séance du jour

    static func today() -> String { D.string(Date()) }

    /// Semaine A/B : suit le cycle des séances (pas le calendrier)
    var week: String {
        if let w = data.cycleWeek { return w }
        let w = Calendar(identifier: .iso8601).component(.weekOfYear, from: Date())
        return ((w % 2 == 1) != data.flip) ? "A" : "B"
    }

    func toggleWeek() {
        data.cycleWeek = week == "A" ? "B" : "A"
        save()
    }

    // MARK: File des séances

    /// Séances terminées (au moins un exercice fait), de la plus ancienne à la plus récente
    var doneLogs: [LogItem] { data.logs.filter { $0.entries.contains { $0.result != "skip" } }.sorted { $0.id < $1.id } }

    /// Prochaine séance : celle qui suit la dernière faite, quel que soit le jour
    func nextDayId() -> String {
        let days = P.days
        guard let last = doneLogs.last, let i = days.firstIndex(where: { $0.id == last.day }) else { return days.first?.id ?? "lun" }
        return days[(i + 1) % days.count].id
    }

    /// Jours écoulés depuis la dernière séance (nil si aucune)
    func daysSinceLast(_ now: Date = Date()) -> Int? {
        guard let l = doneLogs.last else { return nil }
        return Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: D.date(l.date)),
                                               to: Calendar.current.startOfDay(for: now)).day
    }

    /// Après plus de 7 jours sans séance, l'app demande une fois par jour comment reprendre
    var needsReturnPrompt: Bool { (daysSinceLast() ?? 0) > 7 && data.pauseAsked != Store.today() && openSession() == nil }

    func markReturnAsked() {
        data.pauseAsked = Store.today()
        save()
    }

    func restartCycle() {
        data.cycleWeek = "A"
        save()
    }

    /// Baisse conseillée après une pause : 2 % par semaine, au moins 10 %, au plus 40 %, à partir de 14 jours
    static func detrainPct(days: Int) -> Int? {
        guard days >= 14 else { return nil }
        return min(40, max(10, 2 * (days / 7)))
    }

    func detrainAdvices(day: Day, week: String, pct: Int) -> [Advice] {
        var out: [Advice] = []
        for b in day.blocks(week) {
            let f = P.fmt(b, upper: day.upper, week: week)
            for x in b.ex {
                guard let from = last(x, f)?.entry.kg, from > 0 else { continue }
                let st = P.step(x)
                let to = max(st, ((from * (1 - Double(pct) / 100)) / st).rounded(.down) * st)
                guard to < from else { continue }
                out.append(Advice(key: x + "|" + f, ex: x, fmt: f, from: from, to: to,
                                  reason: String(localized: "Reprise : −\(pct) % pour retrouver tes sensations."), feels: []))
            }
        }
        return out
    }

    /// Applique la baisse aujourd'hui, puis remonte vers l'ancienne charge en (semaines d'arrêt ÷ 2) séances
    func applyDetrain(_ advices: [Advice], day: String, week: String, days: Int) {
        var d = draft(day, week)
        let n = max(1, days / 14)
        for a in advices {
            d.kg[a.key] = a.to
            let st = P.step(a.ex)
            let inc = max(st, (((a.from - a.to) / Double(n)) / st).rounded(.up) * st)
            data.ramps[a.key] = Ramp(target: a.from, inc: inc, since: Store.today())
        }
        d.advised = true
        setDraft(d, day, week)
    }

    /// Une séance ne reste pas ouverte plus de 6 h : passé ce délai, elle est enregistrée et fermée
    static let openWindow: TimeInterval = 6 * 3600

    /// Clé du brouillon : la séance ouverte de ce jour de programme (commencée il y a moins de 24 h), sinon celle d'aujourd'hui
    private func draftKey(_ day: String, _ week: String) -> String {
        let k = Store.today() + day + week
        if data.drafts[k] != nil { return k }
        return data.drafts.first { $0.key.count == 10 + day.count + week.count && $0.key.hasSuffix(day + week) && $0.value.isOpen() }?.key ?? k
    }
    /// Date (jour de début) de la séance en cours pour ce jour de programme
    func draftDate(_ day: String, _ week: String) -> String { String(draftKey(day, week).prefix(10)) }
    /// Brouillon à garder : celui d'aujourd'hui ou une séance encore ouverte
    private func isLive(_ k: String, _ d: Draft) -> Bool { d.startedAt == nil ? k.hasPrefix(Store.today()) : d.isOpen() }

    func draft(_ day: String, _ week: String) -> Draft { data.drafts[draftKey(day, week)] ?? Draft() }

    func setDraft(_ d: Draft, _ day: String, _ week: String, now: Date = Date()) {
        var d = d
        // Un repos ou un vélo en cours n'est pas de l'inactivité, même long
        let jusque = data.coach.flatMap { $0.day == day && $0.week == week ? $0.end : nil }
        if let avant = data.drafts[draftKey(day, week)] { d.deduire(depuis: avant, jusque: jusque, now: now) }
        d.touche = now
        if data.drafts.contains(where: { !isLive($0.key, $0.value) }) { closeStaleDrafts(save: false) }
        data.drafts[draftKey(day, week)] = d
        save()
        Rattrapage.reschedule(self)
    }

    /// Une séance ouverte depuis plus de 6 h est enregistrée telle quelle (ce qui a été noté),
    /// puis son résumé est montré une fois.
    func closeStaleDrafts(save doSave: Bool = true) {
        if let a = data.abandon, !a.valable() { data.abandon = nil }
        for (k, d) in data.drafts where !isLive(k, d) && k.count > 11 {
            let date = String(k.prefix(10))
            let rest = String(k.dropFirst(10))
            let day = String(rest.dropLast()), wk = String(rest.suffix(1))
            guard Store.validDate(date), P.defaultDays.contains(where: { $0.id == day }), ["A", "B"].contains(wk) else { continue }
            var log = buildLog(day: P.day(day), week: wk, d, date: date, live: false)
            guard !log.entries.isEmpty else { continue }
            log.id = uniqueLogId(log.id)
            log.auto = true
            // Séance fermée au bout de 6 h : l'entraînement s'arrête à la dernière action notée
            let title = "\(P.day(day).nameL) · \(P.day(day).titleL)", end = log.end ?? Date(), id = log.id
            let bikes = Sante.pauses(log)
            let fmts = log.entries.map(\.fmt), kg = latestKg
            if Store.onMain(false, { Sante.shared.stopLive(save: true, title: title, logId: id, at: end, bikes: bikes, fmts: fmts, kg: kg) }) { log.live = true }
            data.logs.append(log)
            data.summary = log.id
            advanceCycle(after: log)
        }
        data.drafts = data.drafts.filter { isLive($0.key, $0.value) }
        if let c = data.coach, c.date != Store.today(), !draft(c.day, c.week).isOpen() { data.coach = nil }
        if doSave { save() }
        Rattrapage.reschedule(self)
    }

    /// Dernière pesée (calories estimées dans Santé)
    var latestKg: Double? { data.weights.max { $0.date < $1.date }?.kg }

    private func advanceCycle(after log: LogItem) {
        guard log.day == P.days.last?.id else { return }
        data.cycleWeek = log.week == "A" ? "B" : "A"
    }

    /// Termine la séance : enregistre ce qui est fait (séries en cours comprises)
    @discardableResult
    func finishSession(day: Day, week: String) -> LogItem? {
        var d = draft(day.id, week)
        d.deduire(depuis: d, jusque: nil)
        var log = buildLog(day: day, week: week, d, date: draftDate(day.id, week))
        guard !log.entries.isEmpty else {
            Store.onMain(false) { Sante.shared.stopLive(save: false) }
            return nil
        }
        // Deuxième séance du même jour : gardée à côté de la première, jamais à sa place
        log.id = uniqueLogId(log.id)
        // Entraînement en direct : arrêté et écrit dans Santé avec l'identifiant de la séance (la fin de séance ne l'écrit pas une 2e fois)
        let title = "\(day.nameL) · \(day.titleL)", end = log.end ?? Date(), id = log.id
        let bikes = Sante.pauses(log)
        let fmts = log.entries.map(\.fmt), kg = latestKg
            if Store.onMain(false, { Sante.shared.stopLive(save: true, title: title, logId: id, at: end, bikes: bikes, fmts: fmts, kg: kg) }) { log.live = true }
        data.logs.append(log)
        advanceCycle(after: log)
        if data.coach?.day == day.id { data.coach = nil }
        clearDraft(day.id, week)
        return log
    }

    /// Abandonne la séance : rien n'est enregistré ; s'il y avait quelque chose de fait, elle reste restaurable 24 h
    func abandonSession(day: String, week: String, coach: CoachSave? = nil, now: Date = Date()) {
        let cle = draftKey(day, week)
        if let d = data.drafts[cle], !d.res.isEmpty || d.doneSets > 0 {
            data.abandon = Abandon(date: now, day: day, week: week, cle: cle, draft: d, coach: coach)
        }
        data.coach = nil
        clearDraft(day, week)
        Store.onMain(false) { Sante.shared.stopLive(save: false) }
    }

    /// Remet la séance abandonnée comme elle était ; elle redevient la séance en cours
    @discardableResult
    func restaurerSeance(now: Date = Date()) -> String? {
        guard let a = data.abandon, a.valable(now) else { return nil }
        var d = a.draft
        d.deduire(depuis: a.draft, jusque: nil, now: now)
        d.touche = now
        d.reouverte = now
        data.drafts = data.drafts.filter { $0.key.dropFirst(10) != a.cle.dropFirst(10) }
        data.drafts[a.cle] = d
        data.coach = a.coach
        data.coach?.end = nil
        data.coach?.paused = nil
        data.abandon = nil
        save()
        Rattrapage.reschedule(self)
        return a.day
    }

    /// Séance affichée à l'ouverture : celle en cours, sinon celle finie depuis moins de 24 h, sinon la suivante
    func jourAffiche(_ now: Date = Date()) -> String {
        openSession()?.day ?? doneLogs.filter { $0.recente(now) }.max { ($0.end ?? .distantPast) < ($1.end ?? .distantPast) }?.day ?? nextDayId()
    }

    private func clearDraft(_ day: String, _ week: String) {
        data.drafts.removeValue(forKey: draftKey(day, week))
        save()
        Rattrapage.reschedule(self)
    }

    /// Séance commencée aujourd'hui et pas encore enregistrée (pour proposer de la reprendre)
    func openSession() -> (day: String, week: String, draft: Draft)? {
        if let c = data.coach, c.free == nil, c.date == Store.today() || draft(c.day, c.week).isOpen() { return (c.day, c.week, draft(c.day, c.week)) }
        for (k, d) in data.drafts.sorted(by: { $0.key > $1.key }) where isLive(k, d) && d.started != nil && (!d.res.isEmpty || d.doneSets > 0) {
            let date = String(k.prefix(10)), rest = String(k.dropFirst(10))
            guard rest.count > 1 else { continue }
            let day = String(rest.dropLast()), wk = String(rest.suffix(1))
            // Brouillon déjà enregistré (séance commencée avant la séance enregistrée) : rien d'ouvert
            if d.reouverte == nil, data.logs.contains(where: { $0.date == date && $0.day == day && ($0.start ?? .distantPast) >= (d.started ?? .distantFuture) }) { continue }
            return (day, wk, d)
        }
        return nil
    }

    // MARK: Suggestions de charge

    /// Règle : on ne monte pas chaque semaine. On monte après 3 séances « faciles » réussies
    /// à la même charge sur au moins 2 semaines, ou après une séance « trop facile » réussie.
    /// On baisse après 2 séances « très difficiles » ou incomplètes de suite. Sinon on garde.
    static func advise(ex: String, fmt: String, history: [(date: String, e: Entry)]) -> Advice? {
        let h = history.filter { $0.e.result != "skip" }
        guard let lastOne = h.last else { return nil }
        let kg = lastOne.e.kg
        let run = Array(h.reversed().prefix { $0.e.kg == kg }.reversed())
        let step = P.step(ex)
        let key = ex + "|" + fmt
        let feels = run.suffix(4).map { $0.e.feel }
        if lastOne.e.result == "ok" && lastOne.e.feel == 0 {
            return Advice(key: key, ex: ex, fmt: fmt, from: kg, to: kg + step,
                          reason: String(localized: "Tout réussi et jugé trop facile la dernière fois."), feels: feels)
        }
        let last3 = Array(run.suffix(3))
        if last3.count == 3, last3.allSatisfy({ $0.e.result == "ok" && ($0.e.feel ?? 2) <= 1 }),
           let first = run.first,
           D.date(lastOne.date).timeIntervalSince(D.date(first.date)) >= 13 * 86_400 {
            return Advice(key: key, ex: ex, fmt: fmt, from: kg, to: kg + step,
                          reason: String(localized: "À \(nf(kg)) kg depuis plus de 2 semaines, tout réussi et jugé facile 3 fois de suite."),
                          feels: feels)
        }
        let last2 = Array(h.suffix(2))
        if last2.count == 2, last2.allSatisfy({ $0.e.kg == kg && ($0.e.feel == 4 || $0.e.result == "part") }) {
            let down = max(step, ((kg * 0.9) / step).rounded(.down) * step)
            return Advice(key: key, ex: ex, fmt: fmt, from: kg, to: min(down, max(kg - step, 0)),
                          reason: String(localized: "Très difficile ou séries ratées 2 séances de suite."), feels: feels)
        }
        return nil
    }

    func history(_ ex: String, _ fmt: String) -> [(date: String, e: Entry)] {
        data.logs.sorted { $0.id < $1.id }.flatMap { l in
            l.entries.filter { $0.ex == ex && $0.fmt == fmt }.map { (date: l.date, e: $0) }
        }
    }

    func advices(day: Day, week: String) -> [Advice] {
        var out: [Advice] = []
        for b in day.blocks(week) {
            let f = P.fmt(b, upper: day.upper, week: week)
            for x in b.ex {
                if let a = Store.advise(ex: x, fmt: f, history: history(x, f)) { out.append(a) }
            }
        }
        return out
    }

    // MARK: Progression, rangs et skins

    var progression: Progression {
        var p = Rewards.compute(data.logs, glaconsAchetes: data.achatsGlacons.count)
        p.joursFlamme = serie.record
        return p
    }

    var serie: Serie { Series.compute(data.logs, absences: data.absences, achats: data.achatsGlacons, decharges: data.decharges) }

    /// Achat d'un glaçon : jamais plus de 2 en réserve, et jamais au prix d'un rang (le niveau peut baisser)
    func peutAcheterGlacon(_ p: Progression? = nil, _ s: Serie? = nil) -> Bool {
        let p = p ?? progression, s = s ?? serie
        return s.glacons < Series.maxGlacons && p.xpDuRang >= Series.prixGlacon
    }

    @discardableResult
    func acheterGlacon() -> Bool {
        guard peutAcheterGlacon() else { return false }
        data.achatsGlacons.append(Date())
        save()
        return true
    }

    func accepterDecharge(_ lundi: String) {
        guard lundi.count == 10, !data.decharges.contains(lundi) else { return }
        data.decharges.append(lundi)
        save()
        RappelSerie.reschedule(self)
    }

    func equip(_ skin: String) {
        guard Skins.all.contains(where: { $0.id == skin }), Skins.unlocked(skin, progression) else { return }
        data.skin = skin
        save()
    }
}
