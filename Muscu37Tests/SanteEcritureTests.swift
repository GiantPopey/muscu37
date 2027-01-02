import HealthKit
import XCTest
@testable import Muscu37

/// Ce que l'app écrit dans Santé : calories par moment actif, deux vélos, lignes qui manquent
final class SanteEcritureTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_798_000_000)
    private func a(_ min: Double) -> Date { t0.addingTimeInterval(min * 60) }
    private func plage(_ d: Double, _ f: Double) -> DateInterval { DateInterval(start: a(d), end: a(f)) }

    private func velo(_ etape: Int, _ minutes: Int, kcal: Int? = nil, km: Double? = nil) -> Entry {
        var e = Entry(ex: "velo", fmt: "cardio", kg: 0, ok: true, step: etape, res: "ok")
        e.mins = minutes
        e.kcal = kcal
        e.km = km
        return e
    }
    private func seance(_ entries: [Entry]) -> LogItem {
        var l = LogItem(id: "x", date: "2026-12-20", day: "jeu", week: "B", entries: [Entry(ex: "rowing", fmt: "37", kg: 40, ok: true, step: 0, res: "ok")] + entries)
        l.start = a(0)
        l.end = a(100)
        return l
    }

    func testMomentsActifs() {
        XCTAssertEqual(Sante.actives(a(0), a(100), sans: []), [plage(0, 100)])
        XCTAssertEqual(Sante.actives(a(0), a(100), sans: [plage(40, 60)]), [plage(0, 40), plage(60, 100)])
        XCTAssertEqual(Sante.actives(a(0), a(100), sans: [plage(50, 70), plage(40, 60), plage(90, 120)]), [plage(0, 40), plage(70, 90)], "pauses qui se chevauchent ou dépassent")
        XCTAssertEqual(Sante.actives(a(0), a(100), sans: [plage(-10, 5)]), [plage(5, 100)])
        XCTAssertTrue(Sante.actives(a(0), a(10), sans: [plage(0, 10)]).isEmpty)
    }

    /// Vu le 29/12 : 613 kcal écrites, 499 affichées, car la mesure couvrait la pause du vélo
    @MainActor func testLesCaloriesNeCouvrentAucunePause() {
        let moments = Sante.actives(a(0), a(100), sans: [plage(40, 60)])
        let m = Sante.shared.kcalSamples(600, moments, logId: "x").compactMap { $0 as? HKQuantitySample }
        XCTAssertEqual(m.map(\.startDate), [a(0), a(60)])
        XCTAssertEqual(m.map(\.endDate), [a(40), a(100)])
        XCTAssertEqual(m.reduce(0) { $0 + $1.quantity.doubleValue(for: .kilocalorie()) }, 600, accuracy: 0.01)
        XCTAssertTrue(Sante.shared.kcalSamples(nil, moments, logId: "x").isEmpty)
        XCTAssertTrue(Sante.shared.kcalSamples(600, [], logId: "x").isEmpty)
    }

    func testDeuxVelosSansHoraires() {
        let l = seance([velo(1, 10, kcal: 50, km: 3), velo(2, 20, kcal: 120, km: 8)])
        XCTAssertEqual(Sante.velos(l).map(\.plage), [plage(70, 80), plage(80, 100)], "l'un derrière l'autre, jamais superposés")
        XCTAssertEqual(Sante.velo(l, debut: a(70), fin: a(80))?.km, 3)
        XCTAssertEqual(Sante.velo(l, debut: a(80), fin: a(100))?.km, 8, "chacun garde ses valeurs")
        XCTAssertEqual(Sante.velo(l, debut: a(90), fin: a(100))?.km, 3, "écrit avant la 2.19 : la durée départage, pas l'heure")
        XCTAssertEqual(Sante.velo(l, debut: a(80), fin: a(100), etape: 1)?.km, 3, "le numéro d'étape décide")
        XCTAssertEqual(Sante.kcalManquantes(l, velo: true, debut: a(80), fin: a(100), pauses: 0, kg: 90), 120)
        let reste = Sante.actives(a(0), a(100), sans: Sante.pauses(l)).reduce(0) { $0 + $1.duration }
        XCTAssertEqual(reste, 70 * 60, "les deux vélos sortent de la musculation")
    }

    func testDeuxVelosAvecHoraires() {
        var l = seance([velo(1, 10), velo(2, 10)])
        l.timing = [BlockTiming(step: 1, total: 600, work: [], rest: [], end: a(30)), BlockTiming(step: 2, total: 600, work: [], rest: [], end: a(90))]
        XCTAssertEqual(Sante.velos(l).map(\.plage), [plage(20, 30), plage(80, 90)])
    }

    func testLignesQuiManquent() {
        let l = seance([velo(1, 10), velo(2, 20)])
        let muscu = Sante.Ligne(velo: false, debut: a(0)), v1 = Sante.Ligne(velo: true, debut: a(70), etape: 1), v2 = Sante.Ligne(velo: true, debut: a(80), etape: 2)
        XCTAssertFalse(Sante.manquants(l, [muscu, v1, v2]).muscu)
        XCTAssertTrue(Sante.manquants(l, [muscu, v1, v2]).velos.isEmpty)
        XCTAssertEqual(Sante.manquants(l, [muscu, v1]).velos.map(\.entree.step), [2])
        XCTAssertTrue(Sante.manquants(l, [v1, v2]).muscu)
        XCTAssertEqual(Sante.manquants(l, []).velos.count, 2)
        let sansNumero = Sante.Ligne(velo: true, debut: a(70.5))
        XCTAssertEqual(Sante.manquants(l, [muscu, sansNumero]).velos.map(\.entree.step), [2], "ancienne ligne : reconnue à son heure")
        var seul = l
        seul.entries.removeFirst()
        XCTAssertFalse(Sante.manquants(seul, [v1, v2]).muscu, "vélo seul : pas de ligne de musculation")
    }

    func testCarnetDesEcritures() throws {
        let d = try XCTUnwrap(UserDefaults(suiteName: "ecritures"))
        defer { d.removePersistentDomain(forName: "ecritures") }
        Sante.noter("a", t0, d)
        Sante.noter("b", t0, d)
        Sante.noter("a", nil, d)
        XCTAssertEqual(Sante.aEcrire(d), ["b": t0])
        d.set(["x": t0, "y": t0], forKey: Sante.cleRetraits)
        Sante.garder(["x", "z"], d)
        XCTAssertEqual(d.dictionary(forKey: Sante.cleRetraits)?.keys.sorted(), ["y"], "séance restaurée : plus à retirer")
    }

    /// Séance abandonnée que Santé a gardée quand même : seule sa ligne part
    func testLigneDUneSeanceAbandonnee() {
        let a = [t0]
        XCTAssertTrue(Sante.abandonnee(t0.addingTimeInterval(0.4), seance: nil, a))
        XCTAssertFalse(Sante.abandonnee(t0, seance: "x", a), "une séance enregistrée reste")
        XCTAssertFalse(Sante.abandonnee(t0.addingTimeInterval(60), seance: nil, a), "une autre séance reste")
        XCTAssertFalse(Sante.abandonnee(t0, seance: nil, []))
    }
}
