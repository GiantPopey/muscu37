import Foundation
import HealthKit

/// Connexion à l'app Santé d'Apple (facultative, activée dans Réglages).
/// - lit : pesées (ex. Feelfit), apports du jour (ex. CalAI), entraînements ;
/// - écrit : les séances de musculation, comme entraînements (visibles dans Forme ; Strava ne reprend pas les séances des autres apps).
/// Principe du moindre privilège : seuls ces types sont demandés ; rien ne quitte le téléphone.
@MainActor
final class Sante {
    static let shared = Sante()
    let store = HKHealthStore()
    /// Entraînement en direct pendant la séance (voir plus bas)
    var live: LiveSession?

    static var enabled: Bool { UserDefaults.standard.bool(forKey: "sante") && !Store.isUITest }
    var available: Bool { HKHealthStore.isHealthDataAvailable() }

    private let mass = HKQuantityType(.bodyMass)
    private let kcal = HKQuantityType(.dietaryEnergyConsumed)
    private let prot = HKQuantityType(.dietaryProtein)
    private let carbs = HKQuantityType(.dietaryCarbohydrates)
    private let fat = HKQuantityType(.dietaryFatTotal)
    /// Fréquence cardiaque (montre) : confirme une séance déclarée après coup
    private let heart = HKQuantityType(.heartRate)
    /// Calories dépensées (cardio, saisies depuis l'appareil)
    let brule = HKQuantityType(.activeEnergyBurned)
    /// Distance du vélo (saisie depuis l'appareil)
    let distance = HKQuantityType(.distanceCycling)

    /// Affiche la demande d'autorisation d'iOS. Renvoie nil si c'est bon, sinon la raison du refus en clair.
    func requestAccess() async -> String? {
        guard available else { return L("Santé n'est pas disponible sur cet appareil.") }
        do {
            try await store.requestAuthorization(toShare: [HKObjectType.workoutType(), brule, distance],
                                                 read: [mass, kcal, prot, carbs, fat, heart, HKObjectType.workoutType()])
            return nil
        } catch {
            let e = error as NSError
            if e.localizedDescription.localizedCaseInsensitiveContains("entitlement") {
                return String(localized: "iOS refuse l'accès : l'autorisation Santé manque dans la signature de cette installation (fréquent avec une installation gratuite). Détail : \(e.localizedDescription)")
            }
            if e.domain == HKErrorDomain && e.code == HKError.Code.errorAuthorizationDenied.rawValue {
                return String(localized: "Accès refusé. Si Muscu 3/7 apparaît dans Réglages › Santé › Accès aux données et appareils, autorise-le là. Sinon, l'installation n'a pas l'autorisation Santé. Détail : \(e.localizedDescription)")
            }
            return String(localized: "iOS refuse l'accès à Santé. Détail : \(e.localizedDescription) (code \(e.code)).")
        }
    }

    /// Une pesée par jour : la première mesure de la journée (celle du matin).
    func dailyWeights(days: Int = 180) async -> [Weigh] {
        guard available, let start = Calendar.current.date(byAdding: .day, value: -days, to: Date()) else { return [] }
        let pred = HKQuery.predicateForSamples(withStart: start, end: Date())
        let q = HKSampleQueryDescriptor(predicates: [.quantitySample(type: mass, predicate: pred)],
                                        sortDescriptors: [SortDescriptor(\.startDate, order: .forward)])
        guard let samples = try? await q.result(for: store) else { return [] }
        var byDay: [String: Weigh] = [:]
        for s in samples {
            let day = D.string(s.startDate)
            guard byDay[day] == nil else { continue }
            let kg = s.quantity.doubleValue(for: .gramUnit(with: .kilo))
            byDay[day] = Weigh(id: day, date: day, kg: (kg * 10).rounded() / 10, source: "sante")
        }
        return Array(byDay.values)
    }

    struct Nutrition {
        var kcal: Double
        var protein: Double
        var carbs: Double
        var fat: Double
        var isEmpty: Bool { kcal == 0 && protein == 0 && carbs == 0 && fat == 0 }
    }

    func todayNutrition() async -> Nutrition? { await nutrition(on: Date()) }

    /// Repas enregistrés dans Santé pour un jour donné (journée entière, de minuit à minuit)
    func nutrition(on day: Date) async -> Nutrition? {
        guard available else { return nil }
        let start = Calendar.current.startOfDay(for: day)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? day
        let pred = HKQuery.predicateForSamples(withStart: start, end: end)
        func sum(_ t: HKQuantityType, _ u: HKUnit) async -> Double {
            let q = HKStatisticsQueryDescriptor(predicate: .quantitySample(type: t, predicate: pred), options: .cumulativeSum)
            return (try? await q.result(for: store))?.sumQuantity()?.doubleValue(for: u) ?? 0
        }
        return Nutrition(kcal: await sum(kcal, .kilocalorie()),
                         protein: await sum(prot, .gram()),
                         carbs: await sum(carbs, .gram()),
                         fat: await sum(fat, .gram()))
    }

    /// Activités cardio enregistrées dans Santé (Strava, Forme…), avec leur nom affiché
    static let cardioTypes: [HKWorkoutActivityType: String] = [
        .running: L("Course"), .cycling: L("Vélo"), .rowing: L("Rameur"), .walking: L("Marche"), .hiking: L("Randonnée"),
        .swimming: L("Natation"), .elliptical: L("Elliptique"), .stairClimbing: L("Escaliers"), .stairs: L("Escaliers"),
        .crossCountrySkiing: L("Ski de fond"), .highIntensityIntervalTraining: L("HIIT"), .mixedCardio: L("Cardio"),
        .jumpRope: L("Corde à sauter"), .cardioDance: L("Danse"), .handCycling: L("Vélo à bras"), .wheelchairRunPace: L("Fauteuil")
    ]

    /// Minutes de cardio depuis lundi, au total et par activité (les séances de musculation ne comptent pas)
    func cardioThisWeek(now: Date = Date()) async -> (total: Double, byType: [(String, Double)]) {
        guard Sante.enabled, available else { return (0, []) }
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        let start = cal.dateInterval(of: .weekOfYear, for: now)?.start ?? cal.startOfDay(for: now)
        let pred = HKQuery.predicateForSamples(withStart: start, end: now)
        let q = HKSampleQueryDescriptor(predicates: [.workout(pred)], sortDescriptors: [])
        guard let ws = try? await q.result(for: store) else { return (0, []) }
        var by: [String: Double] = [:]
        // Le vélo écrit par l'app est déjà compté depuis les séances
        for w in ws where w.metadata?[Sante.cleSeance] == nil {
            guard let name = Sante.cardioTypes[w.workoutActivityType] else { continue }
            by[name, default: 0] += w.duration / 60
        }
        return (by.values.reduce(0, +), by.sorted { $0.value > $1.value }.map { ($0.key, $0.value) })
    }

    /// Effort réel pendant une absence de l'appli : au moins 10 mesures de pouls, dont un quart au-dessus de 100 bpm.
    /// Sans montre (ou sans accès), renvoie false : la séance déclarée reste à XP réduits.
    func effortConfirmed(from start: Date, to end: Date) async -> Bool {
        guard Sante.enabled, available, end > start else { return false }
        let pred = HKQuery.predicateForSamples(withStart: start, end: end)
        let q = HKSampleQueryDescriptor(predicates: [.quantitySample(type: heart, predicate: pred)], sortDescriptors: [])
        guard let samples = try? await q.result(for: store), samples.count >= 10 else { return false }
        let bpm = HKUnit.count().unitDivided(by: .minute())
        let high = samples.filter { $0.quantity.doubleValue(for: bpm) > 100 }.count
        return Double(high) >= Double(samples.count) * 0.25
    }

    /// Clé de métadonnée qui relie un entraînement de Santé à sa séance (identifiant de la séance)
    nonisolated static let cleSeance = "MuscuLog"

    /// Moments sans musculation : le vélo (il a son propre entraînement) et l'inactivité
    nonisolated static func pauses(_ l: LogItem) -> [DateInterval] {
        bikeIntervals(l) + (l.coupures ?? []).map { DateInterval(start: $0.s, end: max($0.s, $0.e)) }
    }
    /// Plages du vélo dans une séance (son propre entraînement « Vélo » dans Santé)
    nonisolated static func bikeIntervals(_ l: LogItem) -> [DateInterval] { velos(l).map(\.plage) }

    /// Plage de la musculation sans le vélo : un vélo au début ou à la fin raccourcit la séance (à 2 min près),
    /// un vélo au milieu devient une pause. Sinon Santé comptait le vélo deux fois.
    nonisolated static func strengthSpan(start: Date, end: Date, bikes: [DateInterval]) -> (start: Date, end: Date, pauses: [DateInterval]) {
        var s = start, e = end, pauses: [DateInterval] = []
        for b in bikes.sorted(by: { $0.start < $1.start }) {
            if b.start <= s.addingTimeInterval(120) { s = max(s, b.end) }
            else if b.end >= e.addingTimeInterval(-120) { e = min(e, b.start) }
            else if b.start < e { pauses.append(DateInterval(start: max(b.start, s), end: min(b.end, e))) }
        }
        return (s, max(e, s), pauses)
    }

    /// Calories actives estimées (sans montre) : MET du Compendium 2024 selon le format, moins 1 MET de repos.
    /// 3/7 ≈ supersets en circuit (5,8), force ≈ musculation intense (6,0), classique ≈ 8-15 rép. (3,5) ; le vélo a son entraînement.
    nonisolated static func kcalEstimees(fmts: [String], kg: Double?, secondes: Double) -> Double? {
        let m = fmts.compactMap { f -> Double? in
            switch f {
            case "cardio", "cardioF": return nil
            case "37": return 5.8
            case "cl": return 3.5
            default: return 6.0
            }
        }
        guard let kg, kg > 30, secondes > 60, !m.isEmpty else { return nil }
        let met = m.reduce(0, +) / Double(m.count)
        return ((met - 1) * kg * secondes / 3600).rounded()
    }

    /// Échantillon de calories actives de la séance (relié à la séance pour partir avec elle)
    func kcalSample(_ kcal: Double?, start: Date, end: Date, logId: String, etape: Int? = nil) -> [HKSample] {
        guard let kcal, kcal > 0, end > start else { return [] }
        return [HKQuantitySample(type: brule, quantity: HKQuantity(unit: .kilocalorie(), doubleValue: kcal), start: start, end: end,
                                 metadata: Sante.etiquette(logId, etape).merging(["MuscuEstimation": true]) { a, _ in a })]
    }

    nonisolated static func etiquette(_ logId: String, _ etape: Int?) -> [String: Any] {
        var m: [String: Any] = [cleSeance: logId]
        if let etape { m[cleEtape] = etape }
        return m
    }

    nonisolated static func pauseEvents(_ pauses: [DateInterval]) -> [HKWorkoutEvent] {
        pauses.flatMap { p in [HKWorkoutEvent(type: .pause, dateInterval: DateInterval(start: p.start, duration: 0), metadata: nil),
                               HKWorkoutEvent(type: .resume, dateInterval: DateInterval(start: p.end, duration: 0), metadata: nil)] }
    }

    /// Enregistre la séance comme entraînement « Musculation » dans Santé, sans le temps du vélo.
    @discardableResult
    func saveWorkout(start: Date, end: Date, bikes: [DateInterval] = [], title: String, logId: String, fmts: [String] = [], kg: Double? = nil) async -> Bool {
        let span = Sante.strengthSpan(start: start, end: end, bikes: bikes)
        guard Sante.enabled, available, span.end > span.start else { return false }
        let cfg = HKWorkoutConfiguration()
        cfg.activityType = .traditionalStrengthTraining
        cfg.locationType = .indoor
        let b = HKWorkoutBuilder(healthStore: store, configuration: cfg, device: .local())
        do {
            try await b.beginCollection(at: span.start)
            try await b.addMetadata([HKMetadataKeyWorkoutBrandName: L("Muscu 3/7"), "MuscuSeance": title, Sante.cleSeance: logId])
            if !span.pauses.isEmpty { try await b.addWorkoutEvents(Sante.pauseEvents(span.pauses)) }
            let moments = Sante.actives(span.start, span.end, sans: span.pauses)
            let k = kcalSamples(Sante.kcalEstimees(fmts: fmts, kg: kg, secondes: moments.reduce(0) { $0 + $1.duration }), moments, logId: logId)
            if !k.isEmpty { try? await b.addSamples(k) }
            try await b.endCollection(at: span.end)
            // iOS peut rendre « rien » sans erreur : le contrôle relira Santé
            return try await b.finishWorkout() != nil
        } catch {
            return false
        }
    }

    /// Vélo de la séance : entraînement « Vélo » à part (calories et distance notées), qui finit avec la séance.
    /// Le vélo finit à `end` : fin réelle de l'étape chronométrée, ou fin de séance s'il a été coché sans le coach.
    /// Calories notées, sinon `estimation`. Calories et distance partent séparément : un accès coupé n'emporte pas l'autre.
    func saveBike(end: Date, minutes: Double, kcal: Int?, estimation: Double?, km: Double?, logId: String, etape: Int? = nil) async -> Bool {
        guard Sante.enabled, available, minutes > 0 else { return false }
        let start = end.addingTimeInterval(-minutes * 60)
        let cfg = HKWorkoutConfiguration()
        cfg.activityType = .cycling
        cfg.locationType = .indoor
        let b = HKWorkoutBuilder(healthStore: store, configuration: cfg, device: .local())
        let meta = Sante.etiquette(logId, etape)
        var samples: [[HKSample]] = []
        if let kcal, kcal > 0 {
            samples.append([HKQuantitySample(type: brule, quantity: HKQuantity(unit: .kilocalorie(), doubleValue: Double(kcal)), start: start, end: end, metadata: meta)])
        } else {
            samples.append(kcalSample(estimation, start: start, end: end, logId: logId, etape: etape))
        }
        if let km, km > 0 { samples.append([HKQuantitySample(type: distance, quantity: HKQuantity(unit: .meterUnit(with: .kilo), doubleValue: km), start: start, end: end, metadata: meta)]) }
        do {
            try await b.beginCollection(at: start)
            try await b.addMetadata(meta.merging([HKMetadataKeyWorkoutBrandName: L("Muscu 3/7")]) { a, _ in a })
            for x in samples where !x.isEmpty { try? await b.addSamples(x) }
            try await b.endCollection(at: end)
            return try await b.finishWorkout() != nil
        } catch { return false }
    }

    /// Retire de Santé l'entraînement d'une séance supprimée, seulement parmi ceux écrits par l'app :
    /// celui qui porte l'identifiant de la séance, ou, pour les séances d'avant la 2.8.2 (sans identifiant),
    /// celui qui chevauche ses horaires. L'entraînement en direct commence et finit à quelques secondes près
    /// de la séance : un intervalle strict le manquait.
    /// La séance est aussi notée « à retirer » 7 jours : un entraînement encore en cours d'écriture quand la séance
    /// est supprimée (séance effacée juste après l'avoir terminée) est retiré à la prochaine ouverture de l'app.
    func deleteWorkout(logId: String, start: Date?, end: Date?) {
        guard available else { return }
        var r = UserDefaults.standard.dictionary(forKey: Sante.cleRetraits) as? [String: Date] ?? [:]
        r[logId] = Date()
        UserDefaults.standard.set(r, forKey: Sante.cleRetraits)
        remove(logId: logId, start: start, end: end)
    }

    nonisolated static let cleRetraits = "santeARetirer"

    /// À l'ouverture de l'app : retire de nouveau les séances supprimées depuis moins de 7 jours
    func retirerEnAttente(now: Date = Date()) {
        guard Sante.enabled, available else { return }
        var r = UserDefaults.standard.dictionary(forKey: Sante.cleRetraits) as? [String: Date] ?? [:]
        r = r.filter { now.timeIntervalSince($0.value) < 7 * 86400 }
        UserDefaults.standard.set(r, forKey: Sante.cleRetraits)
        for id in r.keys { remove(logId: id, start: nil, end: nil) }
    }

    private func remove(logId: String, start: Date?, end: Date?) {
        // Par l'identifiant de la séance, sans fenêtre horaire (un entraînement en direct peut commencer bien avant la séance)
        let parId = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForObjects(withMetadataKey: Sante.cleSeance, allowedValues: [logId]),
            HKQuery.predicateForObjects(from: HKSource.default())
        ])
        store.execute(HKSampleQuery(sampleType: HKObjectType.workoutType(), predicate: parId, limit: 20, sortDescriptors: nil) { [store] _, res, _ in
            if let w = res, !w.isEmpty { store.delete(w) { _, _ in } }
        })
        // Séances d'avant la 2.8.2 (sans identifiant) : celui qui chevauche ses horaires
        if let start, let end {
            let pred = NSCompoundPredicate(andPredicateWithSubpredicates: [
                HKQuery.predicateForSamples(withStart: start.addingTimeInterval(-15 * 60), end: end.addingTimeInterval(15 * 60), options: []),
                HKQuery.predicateForObjects(from: HKSource.default())
            ])
            store.execute(HKSampleQuery(sampleType: HKObjectType.workoutType(), predicate: pred, limit: 20, sortDescriptors: nil) { [store] _, res, _ in
                let w = (res ?? []).filter { $0.metadata?[Sante.cleSeance] == nil && Sante.chevauche($0.startDate, $0.endDate, start, end) }
                if !w.isEmpty { store.delete(w) { _, _ in } }
            })
        }
        for t in [brule, distance] {
            let kq = HKSampleQuery(sampleType: t, predicate: HKQuery.predicateForObjects(withMetadataKey: Sante.cleSeance, allowedValues: [logId]),
                                   limit: 20, sortDescriptors: nil) { [store] _, res, _ in
                if let r = res, !r.isEmpty { store.delete(r) { _, _ in } }
            }
            store.execute(kq)
        }
    }

    /// Deux plages horaires se chevauchent (à 2 minutes près)
    nonisolated static func chevauche(_ a0: Date, _ a1: Date, _ b0: Date, _ b1: Date) -> Bool {
        a0 < b1.addingTimeInterval(120) && b0 < a1.addingTimeInterval(120)
    }

    /// Importe les pesées de Santé dans l'app (une saisie manuelle du même jour reste prioritaire).
    func syncWeights(into s: Store) async {
        guard Sante.enabled else { return }
        let w = await dailyWeights()
        guard !w.isEmpty else { return }
        s.data.weights = Store.merge(s.data.weights, with: w)
        s.save()
    }
}


// MARK: Entraînement en direct (iOS 26+)

/// Pendant la séance, un vrai entraînement « Musculation » tourne sur l'iPhone, comme quand Strava enregistre.
/// iOS active alors la Concentration Fitness si elle est réglée sur « Quand tu démarres un entraînement »,
/// et la coupe quand l'entraînement s'arrête. À la fin, l'entraînement est écrit dans Santé (une seule fois).
extension Sante {
    /// Réglage (activé par défaut) : Profil › Échauffement et séance
    static var liveEnabled: Bool { UserDefaults.standard.object(forKey: "liveWorkout") as? Bool ?? true }

    var liveRunning: Bool { live != nil }

    func startLive() {
        guard Sante.enabled, Sante.liveEnabled, available, live == nil else { return }
        guard #available(iOS 26.0, *) else { return }
        let cfg = HKWorkoutConfiguration()
        cfg.activityType = .traditionalStrengthTraining
        cfg.locationType = .indoor
        do {
            let session = try HKWorkoutSession(healthStore: store, configuration: cfg)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: cfg)
            let now = Date()
            session.startActivity(with: now)
            live = LiveSession(session: session, builder: builder)
            Task { try? await builder.beginCollection(at: now) }
        } catch {
            live = nil
        }
    }

    /// Arrête l'entraînement tout de suite (une nouvelle séance peut en relancer un aussitôt).
    /// save = false : séance effacée, rien n'est écrit dans Santé. Renvoie true si la séance va être écrite dans Santé.
    @discardableResult
    func stopLive(save: Bool, title: String = "", logId: String = "", at end: Date = Date(), bikes: [DateInterval] = [], fmts: [String] = [], kg: Double? = nil) -> Bool {
        guard let l = live else { return false }
        live = nil
        guard #available(iOS 26.0, *), let session = l.session as? HKWorkoutSession,
              let builder = l.builder as? HKLiveWorkoutBuilder else { return false }
        session.end()
        Sante.ecritures += 1
        Task {
            defer { Sante.ecritures -= 1 }
            do {
                if save {
                    try await builder.addMetadata([HKMetadataKeyWorkoutBrandName: L("Muscu 3/7"), "MuscuSeance": title, Sante.cleSeance: logId])
                    // Sans le vélo (il a son propre entraînement) : vélo final retranché, les autres en pause
                    let s = builder.startDate ?? end
                    let span = Sante.strengthSpan(start: s, end: max(end, s), bikes: bikes)
                    let pauses = span.pauses + (span.start > s ? [DateInterval(start: s, end: span.start)] : [])
                    if !pauses.isEmpty { try await builder.addWorkoutEvents(Sante.pauseEvents(pauses.sorted { $0.start < $1.start })) }
                    // Pas de calories mesurées (pas de montre) : estimation
                    if (builder.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0) <= 0 {
                        let fin = max(span.end, s)
                        let moments = Sante.actives(s, fin, sans: pauses)
                        let k = self.kcalSamples(Sante.kcalEstimees(fmts: fmts, kg: kg, secondes: moments.reduce(0) { $0 + $1.duration }), moments, logId: logId)
                        if !k.isEmpty { try? await builder.addSamples(k) }
                    }
                    try await builder.endCollection(at: max(span.end, s))
                    _ = try await builder.finishWorkout()
                } else {
                    builder.discardWorkout()
                }
            } catch {}
        }
        return save
    }
}

/// Entraînement en cours (types iOS 26 gardés en Any pour rester compatible iOS 17)
struct LiveSession {
    let session: Any
    let builder: Any
}
