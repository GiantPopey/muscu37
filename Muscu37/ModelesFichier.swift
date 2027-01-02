import Foundation
import Observation
import UIKit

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
    /// Défi de chaque semaine (clé : lundi « aaaa-mm-jj »)
    var defis: [String: Defi] = [:]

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
        defis = ((try? c.decode([String: Defi].self, forKey: .defis)) ?? [:]).filter { $0.key.count == 10 && $0.value.propre }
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
    static let exportable: [DataPart] = [.seances, .pesees, .programme, .rappels, .absences, .profil, .reglages]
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
    var defis: [String: Defi]?
    /// Avec le programme : exercices créés, faits un côté à la fois
    var uniEx: [String]?
    /// Depuis la 2.21 ; absents des anciens fichiers et de la version web : rien ne change alors sur ce téléphone
    var rappels: Souple<[Souple<Rappel>]>?
    var profil: Souple<ProfilExporte>?
}

/// Lecture tolérante : une valeur illisible est ignorée, le reste du fichier est gardé
struct Souple<V: Codable>: Codable {
    var v: V?
    init(_ v: V) { self.v = v }
    init(from decoder: Decoder) throws { v = try? V(from: decoder) }
    func encode(to encoder: Encoder) throws { try v.encode(to: encoder) }
}

struct ProfilExporte: Codable {
    var name: String?
    var sex: String?
    /// Barre équipée
    var skin: String?
    /// Photo recadrée seulement, en JPEG de 400 points de côté
    var photo: Data?
}

struct WeekPoint: Identifiable {
    var id: Date { date }
    /// Lundi de la semaine
    var date: Date
    var kg: Double
    /// Première et dernière pesée de cette semaine-là
    var debut: Date
    var fin: Date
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
