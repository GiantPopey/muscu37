import Foundation
import Observation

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
    }
    /// Dernière action notée dans la séance
    var lastActivity: Date? { (times.map(\.s) + times.compactMap(\.e) + [started, declaredAt].compactMap { $0 }).max() }
    /// Début de la séance (première action notée)
    var startedAt: Date? { started ?? times.map(\.s).min() ?? lastActivity }
    /// Séance encore ouverte : moins de 6 h depuis son début (pas « le même jour » : pense aux oiseaux de nuit)
    func isOpen(_ now: Date = Date()) -> Bool {
        guard let s = startedAt else { return false }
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
    case seances, enCours, pesees, programme, rappels, absences, profil
    var id: String { rawValue }
    static let exportable: [DataPart] = [.seances, .pesees, .programme, .absences]
    var title: String {
        switch self {
        case .seances: return String(localized: "Séances, charges et XP")
        case .enCours: return String(localized: "Séance en cours")
        case .pesees: return String(localized: "Pesées saisies dans l'app")
        case .programme: return String(localized: "Programme modifié")
        case .rappels: return String(localized: "Rappels")
        case .absences: return String(localized: "Vacances et blessures")
        case .profil: return String(localized: "Profil, photo et barre")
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
            data.profile.name = "Yen"
            // Test de fluidité des Rangs avec tous les rangs débloqués (images en couleur, animation du rang en cours)
            if ProcessInfo.processInfo.arguments.contains("-rangs-debloques") { data.logs = Store.seancesDeTest(jours: 1150) }
            // Parcours du vélo : chaque jour = seulement le vélo fractionné
            if ProcessInfo.processInfo.arguments.contains("-velo") {
                data.program = P.defaultDays.map { var d = $0; d.plan = [P.cardio(fractionne: true)]; return d }
                data.cardioAjoute = true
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

    func resetProgram() {
        data.program = nil
        applyProgram()
        save()
    }

    @discardableResult
    func addCustom(_ name: String) -> String? {
        let n = Store.cleanText(name)
        guard !n.isEmpty, n.count <= 40, data.customEx.count < 200 else { return nil }
        let id = "c_" + String(UUID().uuidString.prefix(8))
        data.customEx[id] = n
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

    func setDraft(_ d: Draft, _ day: String, _ week: String) {
        if data.drafts.contains(where: { !isLive($0.key, $0.value) }) { closeStaleDrafts(save: false) }
        data.drafts[draftKey(day, week)] = d
        save()
        Rattrapage.reschedule(self)
    }

    /// Une séance ouverte depuis plus de 6 h est enregistrée telle quelle (ce qui a été noté),
    /// puis son résumé est montré une fois.
    func closeStaleDrafts(save doSave: Bool = true) {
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
            if Store.onMain(false, { Sante.shared.stopLive(save: true, title: title, logId: id, at: end) }) { log.live = true }
            data.logs.append(log)
            data.summary = log.id
            advanceCycle(after: log)
        }
        data.drafts = data.drafts.filter { isLive($0.key, $0.value) }
        if let c = data.coach, c.date != Store.today(), !draft(c.day, c.week).isOpen() { data.coach = nil }
        if doSave { save() }
        Rattrapage.reschedule(self)
    }

    private func advanceCycle(after log: LogItem) {
        guard log.day == P.days.last?.id else { return }
        data.cycleWeek = log.week == "A" ? "B" : "A"
    }

    /// Termine la séance : enregistre ce qui est fait (séries en cours comprises)
    @discardableResult
    func finishSession(day: Day, week: String) -> LogItem? {
        let d = draft(day.id, week)
        var log = buildLog(day: day, week: week, d, date: draftDate(day.id, week))
        guard !log.entries.isEmpty else {
            Store.onMain(false) { Sante.shared.stopLive(save: false) }
            return nil
        }
        // Deuxième séance du même jour : gardée à côté de la première, jamais à sa place
        log.id = uniqueLogId(log.id)
        // Entraînement en direct : arrêté et écrit dans Santé avec l'identifiant de la séance (la fin de séance ne l'écrit pas une 2e fois)
        let title = "\(day.nameL) · \(day.titleL)", end = log.end ?? Date(), id = log.id
        if Store.onMain(false, { Sante.shared.stopLive(save: true, title: title, logId: id, at: end) }) { log.live = true }
        data.logs.append(log)
        advanceCycle(after: log)
        if data.coach?.day == day.id { data.coach = nil }
        clearDraft(day.id, week)
        return log
    }

    /// Abandonne la séance sans rien enregistrer
    func abandonSession(day: String, week: String) {
        data.coach = nil
        clearDraft(day, week)
        Store.onMain(false) { Sante.shared.stopLive(save: false) }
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
            if data.logs.contains(where: { $0.date == date && $0.day == day && ($0.start ?? .distantPast) >= (d.started ?? .distantFuture) }) { continue }
            return (day, wk, d)
        }
        return nil
    }

    // MARK: Rattrapage (séance restée ouverte)

    /// Séance restée ouverte sans action depuis au moins 30 min, pas encore rattrapée, avec des étapes non notées
    func catchUp(_ now: Date = Date()) -> (day: String, week: String, away: TimeInterval, blocks: [Int])? {
        guard let o = openSession(), o.draft.declaredAt == nil, let last = o.draft.lastActivity else { return nil }
        let away = now.timeIntervalSince(last)
        guard away >= 30 * 60, away < Store.openWindow else { return nil }
        let d = P.day(o.day)
        let left = d.blocks(o.week).enumerated().filter { !stepDone($0.element, fmt: P.fmt($0.element, upper: d.upper, week: o.week), o.draft) }.map(\.offset)
        return left.isEmpty ? nil : (o.day, o.week, away, left)
    }

    /// Déjà 2 séances récompensées dans les dernières 24 h : la suivante ne rapporte pas d'XP d'étape
    func xpCapped(_ now: Date = Date()) -> Bool {
        data.logs.filter { now.timeIntervalSince($0.start ?? D.date($0.date)) < 24 * 3600 && $0.entries.contains { $0.fast != true && $0.result != "skip" } }
            .count >= Rewards.maxPaidPer24h
    }

    /// Les étapes cochées tiennent-elles dans le temps d'absence ? (au moins la moitié de leur durée prévue)
    static func declarable(planned: [Double], away: TimeInterval) -> Bool { planned.reduce(0, +) * 0.5 <= away }

    /// Note les étapes faites hors de l'appli (une seule fois par séance)
    func declare(day: String, week: String, blocks: [Int], kg: [String: Double], confirmed: Bool, now: Date = Date()) {
        var d = draft(day, week)
        guard d.declaredAt == nil else { return }
        let dd = P.day(day), all = dd.blocks(week)
        for i in blocks where i < all.count {
            let b = all[i], f = P.fmt(b, upper: dd.upper, week: week)
            for x in b.ex {
                let k = x + "|" + f
                d.res[k] = ExRes(state: "ok")
                if let v = kg[k] { d.kg[k] = v }
            }
        }
        d.declared = blocks.sorted()
        d.declaredAt = now
        d.confirmed = confirmed
        setDraft(d, day, week)
    }

    /// Décocher un exercice : on efface son résultat ET les séries que le coach avait notées,
    /// sinon la séance les reprenait à l'enregistrement (et l'XP restait)
    func clearResult(day: String, week: String, block: Int, ex: String, key: String) {
        var d = draft(day, week)
        let real = actual(ex, d)
        d.res[key] = nil
        d.times.removeAll { $0.b == block && $0.x == real && !$0.warm }
        d.rewarded.removeAll { $0 == block }
        setDraft(d, day, week)
    }

    /// Exercices au poids du corps : pas de charge à demander
    static let bodyweight: Set<String> = ["releves", "relevesPointes"]

    /// Exercices de l'étape sans charge connue (ni notée, ni précédente, ni de départ) : clés « exercice|format »
    func missingKg(day: Day, week: String, block i: Int) -> [String] {
        let blocks = day.blocks(week)
        guard i < blocks.count else { return [] }
        let b = blocks[i], f = P.fmt(b, upper: day.upper, week: week), d = draft(day.id, week)
        return b.ex.filter { x in
            let real = actual(x, d)
            return !Store.bodyweight.contains(real) && !P.cardioEx.contains(real) && d.kg[x + "|" + f] == nil && startKg(real, f) == nil
        }.map { $0 + "|" + f }
    }

    /// Exercice réellement fait (prévu ou remplaçant)
    func actual(_ x: String, _ d: Draft) -> String { d.swap[x] ?? x }

    /// Records battus dans une étape (même règle que Rewards : charge réussie plus lourde que toutes les précédentes) : « Nom · 22,5 kg »
    func newRecords(_ b: Block, fmt: String, _ d: Draft) -> [String] {
        var out: [String] = []
        for x in b.ex {
            let k = x + "|" + fmt
            guard (d.res[k]?.state ?? "ok") == "ok", let kg = d.kg[k] else { continue }
            let real = actual(x, d)
            var best: Double? = nil
            for l in data.logs {
                for e in l.entries where e.ex == real && e.fmt == fmt && e.result == "ok" && e.fast != true && e.decl != true {
                    best = max(best ?? 0, e.recordKg)
                }
            }
            if let best, kg > best { out.append(P.name(real) + " · " + nf(kg) + " kg") }
        }
        return out
    }

    func stepDone(_ b: Block, fmt: String, _ d: Draft) -> Bool {
        !b.ex.isEmpty && b.ex.allSatisfy { d.res[$0 + "|" + fmt] != nil }
    }

    var sortedLogs: [LogItem] { data.logs.sorted { $0.id > $1.id } }

    func last(_ ex: String, _ fmt: String) -> (entry: Entry, date: String)? {
        for l in sortedLogs {
            if let e = l.entries.first(where: { $0.ex == ex && $0.fmt == fmt && $0.result != "skip" }) { return (e, l.date) }
        }
        return nil
    }

    /// Charge proposée par défaut : la dernière notée (exercice non sauté), sinon la charge de départ.
    /// Après une longue pause, remonte vers l'ancienne charge par paliers (le ressenti peut accélérer ou freiner).
    func startKg(_ ex: String, _ fmt: String) -> Double? {
        guard let l = last(ex, fmt) else { return P.defaults[ex] }
        let kg = l.entry.kg
        guard let r = data.ramps[ex + "|" + fmt], kg < r.target, l.date >= r.since else { return kg }
        if l.entry.feel == 0 { return r.target }
        if l.entry.feel == 4 || l.entry.result == "part" { return kg }
        return min(r.target, kg + r.inc)
    }

    /// Résultat d'un exercice d'après les séries chronométrées (séance interrompue)
    static func partial(_ marks: [TimeMark], block: Int, ex: String, b: Block) -> ExRes? {
        let done = marks.filter { $0.b == block && $0.w && !$0.warm && $0.x == ex && $0.e != nil }
        guard !done.isEmpty else { return nil }
        if b.kind == .k37 {
            var cycles: [Int] = []
            var prev = 0
            for m in done {
                let n = Int(String(m.l.prefix { $0.isNumber })) ?? 0
                if cycles.isEmpty || n < prev { cycles.append(n) } else { cycles[cycles.count - 1] = n }
                prev = n
            }
            let full = cycles.count >= 2 && cycles.prefix(2).allSatisfy { $0 >= 7 }
            return ExRes(state: full ? "ok" : "part", last: full ? nil : Array(cycles.prefix(2)))
        }
        let n = b.kind == .heavy ? 4 : b.sets
        let sets = P.uni.contains(ex) ? done.count / 2 : done.count
        return sets >= n ? ExRes(state: "ok") : ExRes(state: "part", last: [sets])
    }

    /// Durées par étape à partir des chronos
    static func timing(_ marks: [TimeMark]) -> [BlockTiming] {
        let real = marks.filter { !$0.warm && $0.e != nil }
        return Set(real.map(\.b)).sorted().map { b in
            let m = real.filter { $0.b == b }
            let start = m.map(\.s).min() ?? Date(), end = m.compactMap(\.e).max() ?? start
            func secs(_ t: TimeMark) -> Int { Int(((t.e ?? t.s).timeIntervalSince(t.s)).rounded()) }
            return BlockTiming(step: b, total: Int(end.timeIntervalSince(start).rounded()),
                               work: m.filter(\.w).map(secs), rest: m.filter { !$0.w }.map(secs), end: end)
        }
    }

    /// Construit la séance à enregistrer à partir du brouillon : toutes les étapes, faites ou non,
    /// y compris celles interrompues en cours de route (d'après les séries chronométrées).
    /// Temps prévu d'une étape : repos + environ 25 s par série
    static func plannedSecs(_ b: Block, fmt: String) -> Double {
        let st = P.steps(b, fmt: fmt)
        return st.reduce(0) { $0 + ($1.work ? 25 : Double($1.secs)) }
    }

    /// Étape faite en moins de la moitié de son temps prévu (d'après les chronos), ou cochée sans coach
    static func tooFast(_ times: [TimeMark], block i: Int, b: Block, fmt: String, now: Date = Date()) -> Bool {
        let spent = times.filter { $0.b == i && !$0.warm }.reduce(0.0) { $0 + max(0, ($1.e ?? now).timeIntervalSince($1.s)) }
        return spent < plannedSecs(b, fmt: fmt) * 0.5
    }

    func buildLog(day: Day, week: String, _ d: Draft, date: String = Store.today(), live: Bool = true) -> LogItem {
        var entries: [Entry] = []
        for (i, b) in day.blocks(week, on: date).enumerated() {
            let f = P.fmt(b, upper: day.upper, week: week)
            let declared = d.declared.contains(i)
            let fast = !declared && Store.tooFast(d.times, block: i, b: b, fmt: f)
            for x in b.ex {
                let k = x + "|" + f
                let real = actual(x, d)
                guard let r = d.res[k] ?? Store.partial(d.times, block: i, ex: real, b: b) else { continue }
                let kg = d.kg[k] ?? startKg(real, f) ?? 0
                entries.append(Entry(ex: real, fmt: f, kg: kg, ok: r.state == "ok", step: i, res: r.state,
                                     last: r.last, why: r.why, feel: r.feel, fast: fast && r.state != "skip" ? true : nil,
                                     decl: declared && !d.confirmed ? true : nil))
                entries[entries.count - 1].kcal = r.kcal
                entries[entries.count - 1].resist = r.resist
                entries[entries.count - 1].mins = r.mins
                entries[entries.count - 1].km = r.km
            }
        }
        var log = LogItem(id: date + "-" + day.id, date: date, day: day.id, week: week, entries: entries)
        // Étapes récompensées d'abord, dans l'ordre où elles ont été terminées, puis les autres
        let steps = Set(entries.compactMap(\.step))
        log.order = d.rewarded.filter(steps.contains) + steps.subtracting(d.rewarded).sorted()
        let real = d.times.filter { !$0.warm }
        log.start = d.started ?? d.times.map(\.s).min()
        log.end = live ? Date() : (d.lastActivity ?? log.start)
        if let s = log.start, let e = log.end, e > s { log.active = max(0, e.timeIntervalSince(s) - d.pausedSecs) }
        if !real.isEmpty { log.timing = Store.timing(d.times) }
        let warm = d.times.filter(\.warm).reduce(0.0) { $0 + max(0, ($1.e ?? $1.s).timeIntervalSince($1.s)) }
        if warm >= Double(P.warmMin) { log.warm = Int(warm) }
        return log
    }

    func saveLog(_ l: LogItem) {
        data.logs.removeAll { $0.id == l.id }
        data.logs.append(l)
        save()
    }

    func log(_ id: String) -> LogItem? { data.logs.first { $0.id == id } }

    /// Efface les données choisies. Les pesées lues dans Santé ne sont jamais effacées (elles restent dans Santé de toute façon).
    func reset(_ parts: Set<DataPart>) {
        if parts.contains(.seances) { data.logs = []; data.ramps = [:]; data.summary = nil; data.seenLevel = 0; data.cycleWeek = nil; data.achatsGlacons = []; data.decharges = [] }
        if parts.contains(.enCours) { data.drafts = [:]; data.coach = nil }
        if parts.contains(.pesees) { data.weights.removeAll { $0.source != "sante" } }
        if parts.contains(.programme) { data.program = nil; data.customEx = [:]; data.flip = false; applyProgram() }
        if parts.contains(.rappels) { data.rappels = []; RappelPlanner.reschedule([]) }
        if parts.contains(.absences) { data.absences = []; data.pauseUntil = nil; Absences.reschedule(self); Relances.reschedule(self) }
        if parts.contains(.profil) {
            data.profile = Profile(); data.skin = "acier"
            try? FileManager.default.removeItem(at: photoURL)
            try? FileManager.default.removeItem(at: photoOriginalURL)
        }
        save()
        Rattrapage.reschedule(self)
    }

    func resetAll() { reset(Set(DataPart.allCases)) }

    /// Absence qui couvre ce jour
    func absence(on d: Date) -> Absence? {
        let k = D.string(d)
        return data.absences.first { $0.contains(k) }
    }

    func saveAbsence(_ a: Absence) {
        data.absences.removeAll { $0.id == a.id }
        data.absences.append(a)
        data.absences.sort { $0.start < $1.start }
        save()
        Absences.reschedule(self)
        Relances.reschedule(self)
    }

    func removeAbsence(_ id: String) {
        data.absences.removeAll { $0.id == id }
        save()
        Absences.reschedule(self)
        Relances.reschedule(self)
    }

    /// Fixe l'XP des séances qui n'en ont pas encore (nouvelle séance, ou anciennes séances au premier lancement)
    func sealXP() {
        guard data.logs.contains(where: { $0.xpCap == nil }) else { return }
        let per = Rewards.compute(data.logs).perLog
        for i in data.logs.indices where data.logs[i].xpCap == nil { data.logs[i].xpCap = per[data.logs[i].id] ?? 0 }
    }

    /// Séance enregistrée modifiée : historique et charges à jour ; l'XP ne peut que baisser
    func updateLog(_ l: LogItem) {
        guard !l.entries.isEmpty else { deleteLog(l.id); return }
        var l = l
        let old = log(l.id)
        if l.xpCap == nil { l.xpCap = old?.xpCap }
        for i in l.entries.indices {
            let e = l.entries[i]
            if let o = old?.entries.first(where: { $0.step == e.step && $0.ex == e.ex && $0.extra == e.extra }) {
                l.entries[i].kg0 = o.kg0 ?? o.kg
                if o.late == true { l.entries[i].late = true }
            } else if e.extra != true {
                l.entries[i].late = true
            }
        }
        saveLog(l)
    }

    /// Dernière séance enregistrée aujourd'hui pour ce jour du programme
    func todayLog(_ day: String) -> LogItem? {
        data.logs.filter { $0.day == day && $0.date == Store.today() }.max { ($0.start ?? .distantPast) < ($1.start ?? .distantPast) }
    }

    /// Séance prévue ce jour-là : les jours d'entraînement du programme (lun, mar, jeu, sam),
    /// remplis dans l'ordre du programme à partir de la prochaine séance. Une séance manquée décale les suivantes.
    func plannedDay(on date: String) -> Day? {
        let today = Store.today()
        guard date >= today, !P.days.isEmpty else { return nil }
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        let slots: Set<Int> = [1, 2, 4, 6]
        var idx = P.days.firstIndex { $0.id == nextDayId() } ?? 0
        var cur = D.date(today)
        // Séance déjà faite aujourd'hui : la prochaine commence demain
        if data.logs.contains(where: { $0.date == today }) { cur = cal.date(byAdding: .day, value: 1, to: cur) ?? cur }
        for _ in 0..<800 {
            let k = D.string(cur)
            if k > date { return nil }
            let wd = (cal.component(.weekday, from: cur) + 5) % 7 + 1
            // Pas de séance prévue pendant une absence : le programme reprend après
            if slots.contains(wd), !data.absences.contains(where: { $0.contains(k) }) {
                if k == date { return P.days[idx] }
                idx = (idx + 1) % P.days.count
            }
            guard let n = cal.date(byAdding: .day, value: 1, to: cur) else { return nil }
            cur = n
        }
        return nil
    }

    /// Exécute sur le fil principal (là où vivent Santé et l'interface) ; ailleurs, renvoie la valeur par défaut
    @discardableResult
    static func onMain<T: Sendable>(_ fallback: T, _ f: @MainActor () -> T) -> T {
        Thread.isMainThread ? MainActor.assumeIsolated(f) : fallback
    }

    /// Identifiant libre : « date-jour », sinon « date-jour-2 », « -3 »…
    func uniqueLogId(_ base: String) -> String {
        var id = base, n = 2
        while data.logs.contains(where: { $0.id == id }) { id = base + "-\(n)"; n += 1 }
        return id
    }

    func deleteLog(_ id: String) {
        // L'entraînement écrit dans Santé (et Strava, s'il est relié) part avec la séance
        if let l = log(id), let s = l.start, let e = l.end, !Store.isUITest {
            Task { @MainActor in Sante.shared.deleteWorkout(logId: id, start: s, end: e) }
        }
        data.logs.removeAll { $0.id == id }
        save()
    }

    func addWeight(_ kg: Double, on date: Date) {
        let s = D.string(date)
        data.weights.removeAll { $0.id == s }
        data.weights.append(Weigh(id: s, date: s, kg: kg))
        save()
    }

    func saveRappel(_ r: Rappel) {
        let s = r.sanitized
        if let i = data.rappels.firstIndex(where: { $0.id == s.id }) { data.rappels[i] = s } else { data.rappels.append(s) }
        save()
        RappelPlanner.reschedule(data.rappels)
    }

    func deleteRappel(_ id: String) {
        data.rappels.removeAll { $0.id == id }
        save()
        RappelPlanner.reschedule(data.rappels)
    }

    /// Fusionne les pesées de Santé : une saisie manuelle du même jour reste prioritaire ; valeurs bornées.
    static func merge(_ current: [Weigh], with sante: [Weigh]) -> [Weigh] {
        var byDate: [String: Weigh] = [:]
        for w in current { byDate[w.date] = w }
        for w in sante where validDate(w.date) && w.kg.isFinite && w.kg > 20 && w.kg < 300 {
            if let e = byDate[w.date], e.source == nil { continue }
            byDate[w.date] = Weigh(id: w.date, date: w.date, kg: (w.kg * 10).rounded() / 10, source: "sante")
        }
        return byDate.values.sorted { $0.date < $1.date }
    }

    func deleteWeight(_ id: String) {
        data.weights.removeAll { $0.id == id }
        save()
    }

    func weekly() -> [WeekPoint] {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        var groups: [Date: [Double]] = [:]
        for w in data.weights {
            let d = D.date(w.date)
            let start = cal.dateInterval(of: .weekOfYear, for: d)?.start ?? d
            groups[start, default: []].append(w.kg)
        }
        return groups.map { WeekPoint(date: $0.key, kg: (($0.value.reduce(0, +) / Double($0.value.count)) * 10).rounded() / 10) }
            .sorted { $0.date < $1.date }
    }

    var exerciseKeys: [String] {
        var seen: [String] = []
        for l in sortedLogs {
            for e in l.entries where e.result != "skip" {
                let k = e.ex + "|" + e.fmt
                if !seen.contains(k) { seen.append(k) }
            }
        }
        return seen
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
        p.weeksStreak = serie.record
        return p
    }

    var serie: Serie { Series.compute(data.logs, absences: data.absences, achats: data.achatsGlacons, decharges: data.decharges) }

    /// Achat d'un glaçon : jamais plus de 2 en réserve, et jamais au prix d'un niveau ou d'un rang
    func peutAcheterGlacon(_ p: Progression? = nil, _ s: Serie? = nil) -> Bool {
        let p = p ?? progression, s = s ?? serie
        return s.glacons < Series.maxGlacons && p.xp - Series.prixGlacon >= p.levelStart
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

    // MARK: Sauvegarde

    /// Sauvegarde des données choisies (séances, pesées, programme)
    func exportJSON(_ parts: Set<DataPart> = Set(DataPart.exportable)) -> String {
        let e = ExportFile(v: 2, logs: parts.contains(.seances) ? data.logs : nil,
                           weights: parts.contains(.pesees) ? data.weights : nil,
                           customEx: parts.contains(.programme) ? data.customEx : nil,
                           program: parts.contains(.programme) ? data.program : nil,
                           absences: parts.contains(.absences) ? data.absences : nil)
        guard let d = try? JSONEncoder().encode(e) else { return "{}" }
        return String(decoding: d, as: UTF8.self)
    }

    // MARK: Validation des données importées (OWASP Mobile M4)

    static let maxImportBytes = 2_000_000
    private static let dateRx = try! NSRegularExpression(pattern: "^\\d{4}-\\d{2}-\\d{2}$")
    private static let fmts: Set<String> = ["37", "cl", "4×5", "4×8"]
    private static let results: Set<String> = ["ok", "part", "skip"]

    static func validDate(_ s: String) -> Bool {
        s.count == 10
            && dateRx.firstMatch(in: s, range: NSRange(location: 0, length: s.utf16.count)) != nil
            && D.f.date(from: s) != nil
    }
    static func clampKg(_ v: Double) -> Double? {
        guard v.isFinite, v >= 0, v <= 500 else { return nil }
        return (v * 10).rounded() / 10
    }
    private static func clean(_ l: LogItem) -> LogItem? {
        guard validDate(l.date), P.defaultDays.contains(where: { $0.id == l.day }), ["A", "B"].contains(l.week) else { return nil }
        let entries = l.entries.prefix(60).compactMap { e -> Entry? in
            guard P.known(e.ex), fmts.contains(e.fmt), let kg = clampKg(e.kg) else { return nil }
            let res = e.res.flatMap { results.contains($0) ? $0 : nil }
            let last = e.last.map { Array($0.prefix(4).map { min(max($0, 0), 10) }) }
            let why = e.why.map { cleanText($0, max: 40) }.flatMap { $0.isEmpty ? nil : $0 }
            let feel = e.feel.flatMap { (0...4).contains($0) ? $0 : nil }
            let step = e.step.flatMap { (0...30).contains($0) ? $0 : nil }
            var x = Entry(ex: e.ex, fmt: e.fmt, kg: kg, ok: res.map { $0 == "ok" } ?? e.ok, step: step,
                          res: res, last: last, why: why, feel: feel)
            x.kcal = e.kcal.flatMap { (1...5000).contains($0) ? $0 : nil }
            x.resist = e.resist.map { Array($0.prefix(2).map { min(max($0, 0), 100) }) }
            x.mins = e.mins.flatMap { (1...300).contains($0) ? $0 : nil }
            x.km = e.km.flatMap { $0 > 0 && $0 <= 500 ? $0 : nil }
            return x
        }
        return LogItem(id: l.date + "-" + l.day, date: l.date, day: l.day, week: l.week, entries: entries)
    }
    private static func clean(_ w: Weigh) -> Weigh? {
        guard validDate(w.date), w.kg.isFinite, w.kg > 20, w.kg < 300 else { return nil }
        return Weigh(id: w.date, date: w.date, kg: (w.kg * 10).rounded() / 10)
    }

    func importJSON(_ s: String) -> Int? {
        guard s.utf8.count <= Store.maxImportBytes,
              let d = s.data(using: .utf8),
              let e = try? JSONDecoder().decode(ExportFile.self, from: d) else { return nil }
        if let c = e.customEx {
            for (k, v) in Store.cleanCustom(c) where data.customEx.count < 200 { data.customEx[k] = v }
            applyProgram()
        }
        let logs = (e.logs ?? []).prefix(5000).compactMap { Store.clean($0) }
        let weights = (e.weights ?? []).prefix(5000).compactMap { Store.clean($0) }
        for l in logs {
            data.logs.removeAll { $0.id == l.id }
            data.logs.append(l)
        }
        for w in weights {
            data.weights.removeAll { $0.id == w.id }
            data.weights.append(w)
        }
        // Absences importées : dates valides seulement, au plus 500
        for a in (e.absences ?? []).prefix(500) where Store.validDate(a.start) && Store.validDate(a.end) && a.start <= a.end && ["vacances", "blessure"].contains(a.kind) {
            data.absences.removeAll { $0.id == a.id }
            data.absences.append(a)
        }
        data.absences.sort { $0.start < $1.start }
        Absences.reschedule(self)
        if let p = e.program, p.count == P.defaultDays.count,
           p.allSatisfy({ d in P.defaultDays.contains { $0.id == d.id } && d.plan.count <= 20 && d.plan.allSatisfy { $0.ex.allSatisfy(P.known) } }) {
            data.program = p
            applyProgram()
        }
        save()
        return logs.count
    }
}
