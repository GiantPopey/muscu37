import HealthKit
import UIKit

/// Écriture d'une séance dans Santé, contrôle après coup, entraînement en direct retrouvé.
/// La séance de l'app fait foi : Santé n'en est qu'une copie.
extension Sante {
    /// Numéro d'étape du vélo : deux vélos de même durée restent distincts
    nonisolated static let cleEtape = "MuscuEtape"

    /// Un vélo de la séance et ses horaires
    struct Velo: Equatable {
        let entree: Entry
        let plage: DateInterval
    }

    /// Fin réelle de l'étape chronométrée. Cochés sans le coach : l'un derrière l'autre, jusqu'à la fin de la séance.
    nonisolated static func velos(_ l: LogItem) -> [Velo] {
        guard var fin = l.end else { return [] }
        var r: [Velo] = []
        for x in l.entries.reversed() {
            let m = Series.minutes(x, in: l)
            guard m > 0 else { continue }
            let chrono = l.timing?.first { $0.step == x.step }?.end
            let plage = DateInterval(start: (chrono ?? fin).addingTimeInterval(-m * 60), duration: m * 60)
            if chrono == nil { fin = plage.start }
            r.append(Velo(entree: x, plage: plage))
        }
        return r.reversed()
    }

    /// Le vélo de la séance qui correspond à cette ligne : son numéro d'étape, sinon sa durée (à la minute), puis ses horaires.
    /// Avant la 2.19, deux vélos sans horaires finissaient à la même heure : l'heure seule les confondait.
    nonisolated static func velo(_ l: LogItem, debut: Date, fin: Date, etape: Int? = nil) -> Entry? {
        func ecart(_ v: Velo) -> (Double, TimeInterval) {
            (abs((v.plage.duration - fin.timeIntervalSince(debut)) / 60).rounded(), abs(v.plage.start.timeIntervalSince(debut)))
        }
        let v = velos(l)
        return (v.first { $0.entree.step == etape } ?? v.min { ecart($0) < ecart($1) })?.entree ?? l.entries.first { P.cardioEx.contains($0.ex) && $0.result != "skip" }
    }

    /// Ce qui reste de la plage une fois ces moments retirés, même s'ils se chevauchent
    nonisolated static func actives(_ debut: Date, _ fin: Date, sans: [DateInterval]) -> [DateInterval] {
        var r: [DateInterval] = [], d = debut
        for p in sans.sorted(by: { $0.start < $1.start }) where p.end > d && p.start < fin {
            if p.start > d { r.append(DateInterval(start: d, end: p.start)) }
            d = max(d, p.end)
        }
        if d < fin { r.append(DateInterval(start: d, end: fin)) }
        return r
    }

    /// Calories de la musculation, une mesure par moment actif : Santé retire d'une mesure la part qui tombe pendant une pause
    func kcalSamples(_ kcal: Double?, _ moments: [DateInterval], logId: String, etape: Int? = nil) -> [HKSample] {
        let total = moments.reduce(0) { $0 + $1.duration }
        guard let kcal, total > 0 else { return [] }
        return moments.flatMap { kcalSample(kcal * $0.duration / total, start: $0.start, end: $0.end, logId: logId, etape: etape) }
    }

    // MARK: Écrire, puis contrôler

    /// Séances écrites depuis la 2.19 et pas encore retrouvées dans Santé
    nonisolated static let cleAEcrire = "santeAEcrire"
    static var ecritures = 0
    /// Une seule nouvelle tentative par ouverture de l'app
    private static var tentees: Set<String> = []

    nonisolated static func aEcrire(_ d: UserDefaults = .standard) -> [String: Date] { d.dictionary(forKey: cleAEcrire) as? [String: Date] ?? [:] }
    nonisolated static func noter(_ id: String, _ quand: Date?, _ d: UserDefaults = .standard) {
        var r = aEcrire(d)
        r[id] = quand
        d.set(r, forKey: cleAEcrire)
    }

    /// Écrit la séance : la musculation (sauf si l'entraînement en direct s'en charge) et chaque vélo
    func ecrire(_ l: LogItem, _ s: Store) {
        guard Sante.enabled, available, l.start != nil, l.end != nil else { return }
        Sante.noter(l.id, Date())
        Sante.ecritures += 1
        Task {
            for v in Sante.velos(l) { _ = await ecrireVelo(v, l, s) }
            if l.live != true { _ = await ecrireMuscu(l, s) }
            // L'entraînement en direct finit de s'écrire de son côté
            try? await Task.sleep(for: .seconds(8))
            Sante.ecritures -= 1
            await controler(s)
        }
    }

    private func ecrireMuscu(_ l: LogItem, _ s: Store) async -> Bool {
        guard let debut = l.start, let fin = l.end else { return false }
        guard l.entries.contains(where: { !P.cardioEx.contains($0.ex) }) else { return true }
        let d = P.day(l.day)
        return await saveWorkout(start: debut, end: fin, bikes: Sante.pauses(l), title: "\(d.nameL) · \(d.titleL)", logId: l.id, fmts: l.entries.map(\.fmt), kg: s.latestKg)
    }

    private func ecrireVelo(_ v: Velo, _ l: LogItem, _ s: Store) async -> Bool {
        let m = v.plage.duration / 60
        return await saveBike(end: v.plage.end, minutes: m, kcal: v.entree.kcal, estimation: s.caloriesVelo(v.entree.fmt == "cardioF", m), km: v.entree.km,
                              logId: l.id, etape: v.entree.step)
    }

    /// Relit Santé pour les séances écrites depuis moins de 7 jours et réécrit une ligne qui manque.
    /// Une lecture impossible (iPhone verrouillé) ne prouve rien : on ne touche à rien. Une ligne retrouvée une fois
    /// n'est plus jamais réécrite : effacée ensuite dans Santé, elle reste effacée.
    func controler(_ s: Store, now: Date = Date()) async {
        guard Sante.enabled, available, Sante.ecritures == 0, UIApplication.shared.isProtectedDataAvailable else { return }
        await reprendreCorrection(s)
        for (id, quand) in Sante.aEcrire() where !Sante.tentees.contains(id) {
            guard now.timeIntervalSince(quand) < 7 * 86400, let l = s.log(id) else { Sante.noter(id, nil); continue }
            let pred = NSCompoundPredicate(andPredicateWithSubpredicates: [
                HKQuery.predicateForObjects(withMetadataKey: Sante.cleSeance, allowedValues: [id]), HKQuery.predicateForObjects(from: HKSource.default())
            ])
            func lire() async -> (muscu: Bool, velos: [Velo])? {
                guard let ws = try? await HKSampleQueryDescriptor(predicates: [.workout(pred)], sortDescriptors: []).result(for: store) else { return nil }
                return Sante.manquants(l, ws.map { Ligne(velo: $0.workoutActivityType == .cycling, debut: $0.startDate, etape: $0.metadata?[Sante.cleEtape] as? Int) })
            }
            // Réservé avant toute attente : deux contrôles en même temps écriraient la ligne deux fois
            guard Sante.ecritures == 0, !Sante.tentees.contains(id) else { continue }
            Sante.tentees.insert(id)
            Sante.ecritures += 1
            defer { Sante.ecritures -= 1 }
            // Lecture impossible (iPhone verrouillé) : nouvel essai au prochain retour dans l'app
            guard var manque = await lire() else { Sante.tentees.remove(id); continue }
            // Écrite iPhone verrouillé, une ligne n'apparaît qu'un peu après le déverrouillage : relue avant d'être réécrite
            if manque.muscu || !manque.velos.isEmpty {
                try? await Task.sleep(for: .seconds(5))
                guard s.log(id) != nil, let encore = await lire() else { Sante.tentees.remove(id); continue }
                manque = encore
            }
            var fait = true
            for v in manque.velos {
                await retirerMesures(id, etape: v.entree.step)
                fait = await ecrireVelo(v, l, s) && fait
            }
            if manque.muscu {
                await retirerMesures(id, etape: nil)
                fait = await ecrireMuscu(l, s) && fait
            }
            if fait { Sante.noter(id, nil) }
        }
    }

    /// Une ligne de Santé, réduite à ce qui la relie à la séance
    struct Ligne {
        let velo: Bool
        let debut: Date
        var etape: Int?
    }

    /// Lignes attendues pour cette séance et absentes de Santé
    nonisolated static func manquants(_ l: LogItem, _ lignes: [Ligne]) -> (muscu: Bool, velos: [Velo]) {
        var reste = lignes.filter(\.velo)
        let absents = velos(l).filter { v in
            guard let i = reste.firstIndex(where: { $0.etape.map { $0 == v.entree.step } ?? (abs($0.debut.timeIntervalSince(v.plage.start)) < 120) }) else { return true }
            reste.remove(at: i)
            return false
        }
        var muscu = false
        if let d = l.start, let f = l.end {
            let span = strengthSpan(start: d, end: f, bikes: pauses(l))
            muscu = span.end > span.start && l.entries.contains { !P.cardioEx.contains($0.ex) } && !lignes.contains { !$0.velo }
        }
        return (muscu, absents)
    }

    /// Mesures restées sans entraînement après une écriture coupée : elles compteraient deux fois
    private func retirerMesures(_ id: String, etape: Int?) async {
        let pred = HKQuery.predicateForObjects(withMetadataKey: Sante.cleSeance, allowedValues: [id])
        for t in [brule, distance] {
            let q = HKSampleQueryDescriptor(predicates: [.quantitySample(type: t, predicate: pred)], sortDescriptors: [])
            let r = ((try? await q.result(for: store)) ?? []).filter { $0.metadata?[Sante.cleEtape] as? Int == etape }
            if !r.isEmpty { try? await store.delete(r) }
        }
    }

    /// Séances revenues d'une copie ou d'un fichier : elles ne sont plus « à retirer » de Santé
    nonisolated static func garder(_ ids: [String], _ d: UserDefaults = .standard) {
        guard var r = d.dictionary(forKey: cleRetraits) else { return }
        ids.forEach { r[$0] = nil }
        d.set(r, forKey: cleRetraits)
    }

    // MARK: Séance abandonnée

    nonisolated static let cleAbandons = "santeAbandons"

    /// Jette l'entraînement en direct. iOS en a gardé un dans Santé malgré l'abandon (02/01/2027) : on le jette AVANT d'arrêter la session,
    /// et son début est noté pour retirer la ligne si elle apparaît quand même
    @available(iOS 26.0, *)
    func jeter(_ session: HKWorkoutSession, _ builder: HKLiveWorkoutBuilder) {
        if let debut = builder.startDate ?? session.startDate {
            UserDefaults.standard.set((UserDefaults.standard.array(forKey: Sante.cleAbandons) as? [Date] ?? []) + [debut], forKey: Sante.cleAbandons)
        }
        builder.discardWorkout()
        session.end()
        Task {
            try? await Task.sleep(for: .seconds(5))
            retirerAbandons()
        }
    }

    /// Une ligne sans identifiant de séance, commencée à la seconde d'une séance abandonnée
    nonisolated static func abandonnee(_ debut: Date, seance: String?, _ abandons: [Date]) -> Bool {
        seance == nil && abandons.contains { abs($0.timeIntervalSince(debut)) < 2 }
    }

    /// Après l'abandon, puis à chaque ouverture pendant 7 jours
    func retirerAbandons(_ now: Date = Date()) {
        let a = (UserDefaults.standard.array(forKey: Sante.cleAbandons) as? [Date] ?? []).filter { now.timeIntervalSince($0) < 7 * 86400 }
        UserDefaults.standard.set(a, forKey: Sante.cleAbandons)
        guard let premier = a.min() else { return }
        let pred = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: premier.addingTimeInterval(-2), end: nil, options: .strictStartDate), HKQuery.predicateForObjects(from: HKSource.default())
        ])
        Task {
            let w = ((try? await HKSampleQueryDescriptor(predicates: [.workout(pred)], sortDescriptors: []).result(for: store)) ?? [])
                .filter { Sante.abandonnee($0.startDate, seance: $0.metadata?[Sante.cleSeance] as? String, a) }
            if !w.isEmpty { try? await store.delete(w) }
        }
    }

    // MARK: Entraînement en direct retrouvé

    /// App fermée en pleine séance : iOS garde l'entraînement en direct. Il reprend si la séance est encore ouverte, sinon il est jeté.
    func reprendreDirect(ouverte: () -> Bool) async {
        guard Sante.enabled, available, live == nil else { return }
        guard #available(iOS 26.0, *), let session = try? await store.recoverActiveWorkoutSession() else { return }
        let builder = session.associatedWorkoutBuilder()
        guard ouverte(), live == nil, session.state == .running || session.state == .paused else {
            jeter(session, builder)
            return
        }
        builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: session.workoutConfiguration)
        live = LiveSession(session: session, builder: builder)
    }
}
