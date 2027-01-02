import HealthKit
import UIKit

/// La correction des séances passées, branchée sur Santé
extension Sante {
    /// Marque la copie et ses mesures : identifiant de la ligne remplacée
    nonisolated static let cleCorrige = "MuscuCorrige"

    func corrections(_ s: Store) async -> [CorrectionSante] {
        guard accesCalories == .permis, UIApplication.shared.isProtectedDataAvailable else { return [] }
        await reprendreCorrection(s)
        // Coupée et pas encore finie : rien d'autre à proposer
        guard Sante.correctionEnCours() == nil, let lu = await lire() else { return [] }
        return Sante.corrections(lu.muscu, velos: lu.velos) { s.log($0) }
    }

    /// Une seule écriture dans Santé à la fois : ni pendant « Compléter », ni pendant le contrôle d'une séance
    func corriger(_ c: CorrectionSante, _ s: Store) async -> Issue {
        guard accesCalories == .permis, UIApplication.shared.isProtectedDataAvailable, reserver() else { return .occupe }
        defer { liberer() }
        return await Sante.corriger(c, self, log: { s.log($0) })
    }

    /// À l'ouverture de l'app, et à celle de la page Santé
    func reprendreCorrection(_ s: Store) async {
        guard Sante.enabled, available, Sante.correctionEnCours() != nil, UIApplication.shared.isProtectedDataAvailable, reserver() else { return }
        defer { liberer() }
        _ = await Sante.reprendre(self, log: { s.log($0) })
    }

    private func reserver() -> Bool {
        guard !Sante.enCompletion, Sante.ecritures == 0 else { return false }
        Sante.enCompletion = true
        Sante.ecritures += 1
        return true
    }
    private func liberer() {
        Sante.enCompletion = false
        Sante.ecritures -= 1
    }
}

extension Sante: CoffreSante {
    private var deLApp: NSPredicate { HKQuery.predicateForObjects(from: HKSource.default()) }
    private func et(_ p: NSPredicate) -> NSPredicate { NSCompoundPredicate(andPredicateWithSubpredicates: [p, deLApp]) }
    private func entrainements(_ p: NSPredicate) async throws -> [HKWorkout] {
        try await HKSampleQueryDescriptor(predicates: [.workout(et(p))], sortDescriptors: []).result(for: store)
    }
    private func calories(_ p: NSPredicate) async throws -> [HKQuantitySample] {
        try await HKSampleQueryDescriptor(predicates: [.quantitySample(type: brule, predicate: et(p))], sortDescriptors: []).result(for: store)
    }

    func lire() async -> (muscu: [LigneSante], velos: [String: [DateInterval]])? {
        do {
            var muscu: [LigneSante] = [], velos: [String: [DateInterval]] = [:]
            for w in try await entrainements(HKQuery.predicateForObjects(withMetadataKey: Sante.cleSeance)) {
                let id = w.metadata?[Sante.cleSeance] as? String ?? ""
                if w.workoutActivityType == .cycling { velos[id, default: []].append(DateInterval(start: w.startDate, end: w.endDate)) }
                guard w.workoutActivityType == .traditionalStrengthTraining else { continue }
                let m = try await calories(HKQuery.predicateForObjects(from: w)).map {
                    MesureSante(id: $0.uuid, plage: DateInterval(start: $0.startDate, end: $0.endDate), kcal: $0.quantity.doubleValue(for: .kilocalorie()),
                                estimee: $0.metadata?["MuscuEstimation"] != nil)
                }
                muscu.append(LigneSante(id: w.uuid, logId: id, debut: w.startDate, fin: w.endDate, pauses: Sante.pausesNotees(w),
                                        affiche: w.statistics(for: brule)?.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0, mesures: m,
                                        copieDe: (w.metadata?[Sante.cleCorrige] as? String).flatMap(UUID.init(uuidString:))))
            }
            return (muscu, velos)
        } catch { return nil }
    }

    func mesures(copieDe id: UUID) async -> [UUID]? {
        try? await calories(HKQuery.predicateForObjects(withMetadataKey: Sante.cleCorrige, allowedValues: [id.uuidString])).map(\.uuid)
    }

    func copier(_ c: CorrectionSante) async -> Bool {
        guard let w = try? await entrainements(HKQuery.predicateForObject(with: c.id)).first else { return false }
        let marque = [Sante.cleCorrige: c.id.uuidString]
        let conf = HKWorkoutConfiguration()
        conf.activityType = w.workoutActivityType
        conf.locationType = .indoor
        let b = HKWorkoutBuilder(healthStore: store, configuration: conf, device: .local())
        do {
            try await b.beginCollection(at: c.debut)
            // Les clés privées d'iOS ne se recopient pas
            try await b.addMetadata((w.metadata ?? [:]).filter { !$0.key.hasPrefix("_") }.merging(marque) { _, m in m })
            let pauses = zip(c.moments, c.moments.dropFirst()).map { DateInterval(start: $0.end, end: $1.start) }
            let autres = (w.workoutEvents ?? []).filter { ![.pause, .resume].contains($0.type) && $0.dateInterval.start >= c.debut && $0.dateInterval.end <= c.fin }
            if !pauses.isEmpty || !autres.isEmpty { try await b.addWorkoutEvents(Sante.pauseEvents(pauses) + autres) }
            let etiquette = Sante.etiquette(c.logId, nil).merging(["MuscuEstimation": true]) { a, _ in a }.merging(marque) { a, _ in a }
            try await b.addSamples(c.moments.map {
                HKQuantitySample(type: brule, quantity: HKQuantity(unit: .kilocalorie(), doubleValue: c.kcal * $0.duration / c.duree), start: $0.start, end: $0.end, metadata: etiquette)
            })
            try await b.endCollection(at: c.fin)
            return try await b.finishWorkout() != nil
        } catch {
            // Ses mesures restent dans Santé, marquées : elles sont retirées ensuite
            b.discardWorkout()
            return false
        }
    }

    /// Les entraînements d'abord, puis leurs mesures, en une fois
    func retirer(_ ids: [UUID]) async -> Bool {
        guard !ids.isEmpty else { return true }
        let p = HKQuery.predicateForObjects(with: Set(ids))
        guard let w = try? await entrainements(p), let m = try? await calories(p) else { return false }
        let tout: [HKObject] = w + m
        guard !tout.isEmpty else { return true }
        return (try? await store.delete(tout)) != nil
    }
}
