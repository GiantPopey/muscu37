import HealthKit
import SwiftUI

/// Calories dans Santé : accès coupé, estimation du vélo, séances passées à compléter.
extension Sante {
    enum Acces { case inconnu, coupe, permis }

    /// Droit d'écrire les calories. iOS le dit pour l'écriture (jamais pour la lecture) et ne redemande pas un accès déjà refusé.
    var accesCalories: Acces {
        guard Sante.enabled, available else { return .inconnu }
        switch store.authorizationStatus(for: brule) {
        case .sharingAuthorized: return .permis
        case .sharingDenied: return .coupe
        default: return .inconnu
        }
    }

    /// Alerte d'après séance : une fois par coupure
    nonisolated static let cleAlerte = "caloriesAlerte"
    func alerterCalories() -> Bool {
        let d = UserDefaults.standard
        switch accesCalories {
        case .permis: d.removeObject(forKey: Sante.cleAlerte); return false
        case .inconnu: return false
        case .coupe:
            guard !d.bool(forKey: Sante.cleAlerte) else { return false }
            d.set(true, forKey: Sante.cleAlerte)
            return true
        }
    }

    /// Vélo sans calories notées : MET du Compendium 2024, moins 1 MET de repos.
    /// Tranquille 4,0 (50 W, code 01214) ; minutes fortes 8,8 (code 01305), soit 6 min sur 20, le reste tranquille.
    /// Repère du 28/12 : 94 kcal affichées par un vélo Matrix pour 20 min de fractionné, d'où des valeurs prudentes.
    nonisolated static func kcalVelo(fractionne: Bool, minutes: Double, kg: Double?) -> Double? {
        guard let kg, kg > 30, minutes > 0 else { return nil }
        let met = fractionne ? 0.3 * 8.8 + 0.7 * 4 : 4
        return ((met - 1) * kg * minutes / 60).rounded()
    }

    /// Calories de cet entraînement : celles notées sur le vélo, sinon l'estimation
    nonisolated static func kcalManquantes(_ l: LogItem, velo: Bool, debut: Date, fin: Date, pauses: Double, kg: Double?, rythme: (Bool) -> Double? = { _ in nil }) -> Double? {
        if velo {
            guard let e = l.entries.first(where: { P.cardioEx.contains($0.ex) && $0.result != "skip" }) else { return nil }
            let f = e.fmt == "cardioF", m = fin.timeIntervalSince(debut) / 60
            return e.kcal.map(Double.init) ?? rythme(f).map { ($0 * m).rounded() } ?? kcalVelo(fractionne: f, minutes: m, kg: kg)
        }
        return kcalEstimees(fmts: l.entries.map(\.fmt), kg: kg, secondes: fin.timeIntervalSince(debut) - pauses)
    }

    // MARK: Séances passées

    /// Entraînements écrits par l'app, sans calories, avec leur séance. Jamais ceux d'une autre app.
    private func incomplets(_ logs: [LogItem]) async -> [(HKWorkout, LogItem, jumeau: Bool)] {
        guard accesCalories == .permis else { return [] }
        let pred = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForObjects(withMetadataKey: Sante.cleSeance), HKQuery.predicateForObjects(from: HKSource.default())
        ])
        let q = HKSampleQueryDescriptor(predicates: [.workout(pred)], sortDescriptors: [])
        guard let ws = try? await q.result(for: store) else { return [] }
        let parId = Dictionary(logs.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        func plein(_ w: HKWorkout) -> Bool { (w.statistics(for: brule)?.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0) > 0 }
        func id(_ w: HKWorkout) -> String { w.metadata?[Sante.cleSeance] as? String ?? "" }
        return ws.filter { !plein($0) }.compactMap { w in
            guard let l = parId[id(w)] else { return nil }
            // Copie déjà complétée (app fermée au milieu) : il ne reste qu'à retirer celui-ci
            let jumeau = ws.contains { plein($0) && id($0) == l.id && $0.workoutActivityType == w.workoutActivityType && abs($0.startDate.timeIntervalSince(w.startDate)) < 2 }
            return (w, l, jumeau)
        }
    }

    /// Sans pesée, rien à estimer : ces séances ne sont pas annoncées
    func seancesACompleter(_ s: Store) async -> Int {
        Set(await incomplets(s.data.logs).filter { $0.2 || calories($0.0, $0.1, s) != nil }.map(\.1.id)).count
    }

    private func calories(_ w: HKWorkout, _ l: LogItem, _ s: Store) -> Double? {
        let ev = w.workoutEvents ?? []
        let pauses = zip(ev.filter { $0.type == .pause }, ev.filter { $0.type == .resume })
            .reduce(0.0) { $0 + max(0, $1.1.dateInterval.start.timeIntervalSince($1.0.dateInterval.start)) }
        return Sante.kcalManquantes(l, velo: w.workoutActivityType == .cycling, debut: w.startDate, fin: w.endDate, pauses: pauses, kg: s.poids(le: l.date), rythme: s.rythmeVelo)
    }

    /// Un entraînement enregistré ne change plus : on en écrit une copie avec ses calories, puis on retire l'ancien.
    /// L'ancien ne part jamais avant que la copie soit enregistrée. Renvoie le nombre de séances complétées.
    func completer(_ s: Store) async -> Int {
        var faites: Set<String> = []
        for (w, l, jumeau) in await incomplets(s.data.logs) {
            if !jumeau {
                guard let kcal = calories(w, l, s),
                      await copier(w, kcal: kcal, km: w.workoutActivityType == .cycling ? l.entries.compactMap(\.km).first : nil, logId: l.id) else { continue }
            }
            // Ses mesures (calories, distance) sont des objets à part : sans elles, la distance compterait deux fois
            let mesures = await mesures(w)
            guard (try? await store.delete(w)) != nil else { continue }
            if !mesures.isEmpty { try? await store.delete(mesures) }
            faites.insert(l.id)
        }
        return faites.count
    }

    /// Calories et distance reliées à cet entraînement, écrites par l'app
    private func mesures(_ w: HKWorkout) async -> [HKQuantitySample] {
        var r: [HKQuantitySample] = []
        for t in [brule, distance] {
            let p = NSCompoundPredicate(andPredicateWithSubpredicates: [HKQuery.predicateForObjects(from: w), HKQuery.predicateForObjects(from: HKSource.default())])
            r += (try? await HKSampleQueryDescriptor(predicates: [.quantitySample(type: t, predicate: p)], sortDescriptors: []).result(for: store)) ?? []
        }
        return r
    }

    private func copier(_ w: HKWorkout, kcal: Double, km note: Double?, logId: String) async -> Bool {
        let c = HKWorkoutConfiguration()
        c.activityType = w.workoutActivityType
        c.locationType = .indoor
        let b = HKWorkoutBuilder(healthStore: store, configuration: c, device: .local())
        do {
            try await b.beginCollection(at: w.startDate)
            // Les clés privées d'iOS ne se recopient pas
            try await b.addMetadata((w.metadata ?? [Sante.cleSeance: logId]).filter { !$0.key.hasPrefix("_") })
            if let e = w.workoutEvents, !e.isEmpty { try await b.addWorkoutEvents(e) }
            try await b.addSamples(kcalSample(kcal, start: w.startDate, end: w.endDate, logId: logId))
            if let km = w.statistics(for: distance)?.sumQuantity() ?? note.map({ HKQuantity(unit: .meterUnit(with: .kilo), doubleValue: $0) }) {
                try? await b.addSamples([HKQuantitySample(type: distance, quantity: km, start: w.startDate, end: w.endDate, metadata: [Sante.cleSeance: logId])])
            }
            try await b.endCollection(at: w.endDate)
            return try await b.finishWorkout() != nil
        } catch {
            b.discardWorkout()
            return false
        }
    }

    @MainActor static func ouvrirSante() {
        if let u = URL(string: "x-apple-health://") { UIApplication.shared.open(u) }
    }
}

extension Store {
    /// Calories par minute notées sur les 5 derniers vélos du même type (médiane) : l'app apprend du vélo de la salle
    func rythmeVelo(_ fractionne: Bool) -> Double? {
        let fmt = fractionne ? "cardioF" : "cardio"
        var v: [Double] = []
        for l in sortedLogs where v.count < 5 {
            for e in l.entries where e.fmt == fmt {
                let m = Series.minutes(e, in: l)
                if let k = e.kcal, k > 0, m >= 3 { v.append(Double(k) / m) }
            }
        }
        return Tempo.median(v)
    }
    /// Calories proposées pour un vélo sans saisie : à son rythme, sinon d'après son poids
    func caloriesVelo(_ fractionne: Bool, _ minutes: Double) -> Double? {
        rythmeVelo(fractionne).map { ($0 * minutes).rounded() } ?? Sante.kcalVelo(fractionne: fractionne, minutes: minutes, kg: latestKg)
    }

    /// Poids le plus proche de cette date
    func poids(le date: String) -> Double? {
        let d = D.date(date)
        return data.weights.min { abs(D.date($0.date).timeIntervalSince(d)) < abs(D.date($1.date).timeIntervalSince(d)) }?.kg
    }
}

/// Après une séance, une seule fois : l'accès aux calories est coupé, et comment le rétablir
struct CaloriesCoupees: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    Image(systemName: "heart.fill").font(.system(size: 28)).foregroundStyle(T.accent)
                        .frame(width: 64, height: 64).background(Circle().fill(T.accentSoft)).padding(.top, 34).padding(.bottom, 18)
                    Text("Tes calories n'arrivent pas dans Santé").font(.title.weight(.heavy)).foregroundStyle(T.ink)
                        .padding(.horizontal, 28).accessibilityIdentifier("calories-coupees")
                    Text("L'accès « Énergie active » est coupé. Ta séance, elle, est bien enregistrée.").font(.body).foregroundStyle(T.sub)
                        .padding(.horizontal, 30).padding(.top, 10)
                    VStack(spacing: 0) {
                        etape(1, L("Ouvre Santé, puis Partage"))
                        Divider()
                        etape(2, L("Touche Apps, puis Muscu 3/7"))
                        Divider()
                        etape(3, L("Allume « Énergie active »"))
                    }
                    .padding(.horizontal, 16).card().padding(.horizontal, 16).padding(.top, 22)
                    Text("iOS ne permet pas à l'app de l'allumer elle-même.").font(.footnote).foregroundStyle(T.sub).padding(.horizontal, 32).padding(.top, 12)
                }
                .multilineTextAlignment(.center)
            }
            .scrollBounceBehavior(.basedOnSize)
            Button("Ouvrir Santé") { Sante.ouvrirSante(); dismiss() }.buttonStyle(PrimaryButton(color: T.accent)).padding(.horizontal, 20)
            Button("Plus tard") { dismiss() }.font(.headline).foregroundStyle(T.sub).frame(minHeight: 50).padding(.bottom, 8)
                .accessibilityIdentifier("calories-plus-tard")
        }
        .background(T.bg.ignoresSafeArea())
    }

    private func etape(_ n: Int, _ texte: String) -> some View {
        HStack(spacing: 14) {
            Text(verbatim: "\(n)").font(.subheadline.weight(.heavy)).foregroundStyle(T.accent).frame(width: 30, height: 30).background(Circle().fill(T.accentSoft))
            Text(texte).font(.callout.weight(.semibold)).foregroundStyle(T.ink)
            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.leading).frame(minHeight: 60)
        .accessibilityElement(children: .combine)
    }
}

/// Lignes « calories » de la section Santé du profil
struct LignesCalories: View {
    let acces: Sante.Acces
    let manquantes: Int
    var enCours = false
    var completer: () -> Void = {}
    var activer: () -> Void = {}

    var body: some View {
        if acces == .coupe {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(T.part)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Calories coupées").fontWeight(.semibold)
                    Text("Santé › Partage › Apps › Muscu 3/7 › Énergie active").font(.caption).foregroundStyle(T.sub)
                }
                Spacer(minLength: 4)
                Button("Activer", action: activer).buttonStyle(CapsuleRouge(doux: true)).accessibilityIdentifier("calories-activer")
            }
        } else if acces == .permis, manquantes > 0 {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(T.ok)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Calories activées").fontWeight(.semibold)
                        Text(manquantes == 1 ? L("1 séance passée n'en a pas") : String(localized: "\(manquantes) séances passées n'en ont pas")).font(.caption).foregroundStyle(T.sub)
                    }
                }
                Button(action: completer) {
                    if enCours { ProgressView().tint(.white) } else { Text(manquantes == 1 ? L("Compléter la séance") : String(localized: "Compléter les \(manquantes) séances")) }
                }
                .buttonStyle(PrimaryButton(color: T.accent)).disabled(enCours).accessibilityIdentifier("calories-completer")
                Text("Calories estimées avec ton poids et la durée. Celles déjà notées ne changent pas.").font(.caption).foregroundStyle(T.sub)
            }
            .padding(.vertical, 4)
        }
    }
}

/// Les mêmes lignes, branchées sur Santé ; relues au retour dans l'app
struct CaloriesSante: View {
    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var phase
    @State private var acces = Sante.Acces.inconnu
    @State private var manquantes = 0
    @State private var enCours = false

    var body: some View {
        Group {
            if acces == .coupe || (acces == .permis && manquantes > 0) {
                LignesCalories(acces: acces, manquantes: manquantes, enCours: enCours, completer: completer, activer: Sante.ouvrirSante)
            }
        }
        .task(id: phase) { if phase == .active { await lire() } }
    }

    private func lire() async {
        acces = Sante.shared.accesCalories
        manquantes = await Sante.shared.seancesACompleter(store)
    }

    private func completer() {
        enCours = true
        Task {
            _ = await Sante.shared.completer(store)
            await lire()
            enCours = false
            Haptics.success()
        }
    }
}
