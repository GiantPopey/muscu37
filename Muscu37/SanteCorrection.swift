import Foundation

/// Corriger dans Santé une séance de musculation aux mauvaises calories (écrite avant la 2.19) : la mesure couvrait une pause
/// ou un vélo. Une copie juste d'abord, relue pour de vrai, puis l'ancienne ligne part. Aucune suppression sans copie relue.

/// Une mesure de calories reliée à une ligne
struct MesureSante: Equatable {
    let id: UUID
    let plage: DateInterval
    let kcal: Double
    /// Estimée par l'appli, pas mesurée par une montre
    let estimee: Bool
}

/// Une ligne « Musculation » écrite par l'appli, telle que Santé la rend
struct LigneSante: Equatable {
    let id: UUID
    let logId: String
    let debut: Date
    let fin: Date
    /// Pauses notées dans la ligne
    let pauses: [DateInterval]
    /// Calories affichées par Santé
    let affiche: Double
    let mesures: [MesureSante]
    /// Ligne remplacée par celle-ci
    var copieDe: UUID?
    var duree: TimeInterval { Sante.actives(debut, fin, sans: pauses).reduce(0) { $0 + $1.duration } }
}

struct CorrectionSante: Codable, Equatable, Identifiable {
    /// L'ancienne ligne et ses mesures
    let id: UUID
    let mesures: [UUID]
    let logId: String
    /// La nouvelle ligne
    let moments: [DateInterval]
    let kcal: Double
    let kcalAvant: Double
    let dureeAvant: TimeInterval
    /// Un vélo était compté, sinon une pause
    let velo: Bool

    var debut: Date { moments[0].start }
    var fin: Date { moments[moments.count - 1].end }
    var duree: TimeInterval { moments.reduce(0) { $0 + $1.duration } }
    /// Sous 2 minutes d'écart, la durée était juste : seules les calories changent
    var dureeChange: Bool { dureeAvant - duree >= 120 }
}

/// Ce que la correction lit et écrit dans Santé (remplacé dans les tests). `nil` : lecture impossible, on ne conclut rien.
@MainActor protocol CoffreSante {
    func lire() async -> (muscu: [LigneSante], velos: [String: [DateInterval]])?
    /// Mesures écrites pour remplacer cette ligne, même restées sans entraînement
    func mesures(copieDe: UUID) async -> [UUID]?
    func copier(_ c: CorrectionSante) async -> Bool
    /// Ce qui n'existe plus est ignoré
    func retirer(_ ids: [UUID]) async -> Bool
}

extension Sante {
    enum Issue { case corrigee, intacte, enAttente, occupe }

    // MARK: Repérer

    /// Rien si la ligne est juste, ou si elle contient autre chose que les estimations de l'appli
    nonisolated static func correction(_ x: LigneSante, _ l: LogItem, velos: [DateInterval]) -> CorrectionSante? {
        let total = x.mesures.reduce(0) { $0 + $1.kcal }
        guard x.copieDe == nil, x.logId == l.id, total > 0, x.mesures.allSatisfy(\.estimee), x.affiche <= total + 1 else { return nil }
        // Le vélo tel qu'il est dans Santé ; absent de Santé, celui de la séance
        let velo = velos.isEmpty ? bikeIntervals(l) : velos
        let sans: [DateInterval] = x.pauses + velo + (l.coupures ?? []).map { DateInterval(start: $0.s, end: max($0.s, $0.e)) }
        func actif(_ a: Date, _ b: Date, _ sans: [DateInterval]) -> TimeInterval { actives(a, b, sans: sans).reduce(0) { $0 + $1.duration } }
        let deborde = x.mesures.reduce(0) { $0 + $1.plage.duration - actif($1.plage.start, $1.plage.end, sans) }
        guard deborde > 60 else { return nil }
        let span = strengthSpan(start: x.debut, end: x.fin, bikes: sans)
        let moments = actives(span.start, span.end, sans: sans).filter { $0.duration >= 1 }
        let duree = moments.reduce(0) { $0 + $1.duration }
        guard duree > 60, x.duree > 0 else { return nil }
        // Les pauses notées étaient déjà hors du calcul : la somme était juste. Sinon, la part du temps compté en trop s'en va.
        let kcal = x.duree - duree < 120 ? total : total * duree / x.duree
        return CorrectionSante(id: x.id, mesures: x.mesures.map(\.id), logId: l.id, moments: moments, kcal: kcal.rounded(), kcalAvant: x.affiche, dureeAvant: x.duree,
                               velo: velo.contains { v in x.mesures.contains { $0.plage.intersection(with: v).map { $0.duration > 60 } ?? false } })
    }

    /// Les séances à corriger, la plus récente d'abord. Une séance qui a déjà deux lignes de musculation n'est pas touchée.
    nonisolated static func corrections(_ muscu: [LigneSante], velos: [String: [DateInterval]], log: (String) -> LogItem?) -> [CorrectionSante] {
        muscu.compactMap { x -> CorrectionSante? in
            guard let l = log(x.logId), !muscu.contains(where: { $0.logId == x.logId && $0.id != x.id && $0.copieDe != x.id }) else { return nil }
            return correction(x, l, velos: velos[x.logId] ?? [])
        }
        .sorted { $0.debut > $1.debut }
    }

    // MARK: Corriger

    nonisolated static let cleCorrection = "santeCorrection"
    nonisolated static func correctionEnCours(_ d: UserDefaults = .standard) -> CorrectionSante? {
        d.data(forKey: cleCorrection).flatMap { try? JSONDecoder().decode(CorrectionSante.self, from: $0) }
    }

    /// Notée avant la copie : une coupure, à n'importe quel moment, se finit à l'ouverture suivante
    static func corriger(_ c: CorrectionSante, _ coffre: CoffreSante, log: (String) -> LogItem?, _ d: UserDefaults = .standard, attente: Double = 3) async -> Issue {
        if correctionEnCours(d) != nil {
            _ = await reprendre(coffre, log: log, d, attente: attente)
            // Une autre séance attend encore : celle-ci n'a pas été touchée
            guard correctionEnCours(d) == nil else { return .occupe }
        }
        // La séance et sa ligne doivent être encore celles que l'écran a montrées
        guard let lu = await coffre.lire(), corrections(lu.muscu, velos: lu.velos, log: log).contains(c), let note = try? JSONEncoder().encode(c) else { return .intacte }
        d.set(note, forKey: cleCorrection)
        let ecrite = lu.muscu.contains { $0.copieDe == c.id }
        let copiee = ecrite ? true : await coffre.copier(c)
        return await finir(c, coffre, copiee: copiee, log: log, d, attente)
    }

    /// Correction coupée en route : finie si la copie est bonne, sinon la copie part et l'ancienne ligne reste
    static func reprendre(_ coffre: CoffreSante, log: (String) -> LogItem?, _ d: UserDefaults = .standard, attente: Double = 3) async -> Issue? {
        guard let c = correctionEnCours(d) else { return nil }
        return await finir(c, coffre, copiee: false, log: log, d, attente)
    }

    private static func finir(_ c: CorrectionSante, _ coffre: CoffreSante, copiee: Bool, log: (String) -> LogItem?, _ d: UserDefaults, _ attente: Double) async -> Issue {
        guard var lu = await coffre.lire() else { return .enAttente }
        // Une ligne tout juste écrite peut mettre un instant à apparaître
        if !lu.muscu.contains(where: { $0.copieDe == c.id }) {
            try? await Task.sleep(for: .seconds(attente))
            guard let encore = await coffre.lire() else { return .enAttente }
            lu = encore
        }
        let copies = lu.muscu.filter { $0.copieDe == c.id }
        guard !copies.isEmpty || !copiee, let marquees = await coffre.mesures(copieDe: c.id) else { return .enAttente }
        // Séance supprimée entre-temps : sa copie part aussi
        let bonne = log(c.logId) == nil ? nil : copies.first { juste($0, c) }
        if let bonne {
            let gardees = Set(bonne.mesures.map(\.id))
            let restes = [c.id] + c.mesures + copies.filter { $0.id != bonne.id }.map(\.id) + marquees.filter { !gardees.contains($0) }
            guard await coffre.retirer(restes), let fin = await coffre.lire(), fin.muscu.contains(where: { $0.id == bonne.id }),
                  !fin.muscu.contains(where: { $0.id == c.id }) else { return .enAttente }
            d.removeObject(forKey: cleCorrection)
            return .corrigee
        }
        // Copie absente ou fausse : elle seule part. Si l'ancienne n'est plus là (séance gardée), on ne retire rien du tout.
        if log(c.logId) == nil || lu.muscu.contains(where: { $0.id == c.id }) {
            guard await coffre.retirer(copies.map(\.id) + marquees) else { return .enAttente }
        }
        d.removeObject(forKey: cleCorrection)
        return .intacte
    }

    /// La copie relue dit bien ce qui était voulu
    nonisolated static func juste(_ x: LigneSante, _ c: CorrectionSante) -> Bool {
        func proche(_ a: Double, _ b: Double, _ e: Double) -> Bool { abs(a - b) <= e }
        return proche(x.debut.timeIntervalSince(c.debut), 0, 1) && proche(x.fin.timeIntervalSince(c.fin), 0, 1) && proche(x.duree, c.duree, 2)
            && x.mesures.count == c.moments.count && proche(x.mesures.reduce(0) { $0 + $1.kcal }, c.kcal, 1) && proche(x.affiche, c.kcal, max(1, c.kcal / 200))
    }
}
