import XCTest
@testable import Muscu37

/// Correction des séances passées dans Santé, sur un faux Santé (valeurs inventées) : coupée à chaque écriture possible, rien ne se perd ni ne se double
@MainActor
final class SanteCorrectionTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_790_000_000)
    private func p(_ a: Double, _ b: Double) -> DateInterval { DateInterval(start: t0.addingTimeInterval(a * 60), end: t0.addingTimeInterval(b * 60)) }
    private var d = UserDefaults.standard

    override func setUp() async throws {
        d = try XCTUnwrap(UserDefaults(suiteName: "correction"))
        d.removePersistentDomain(forName: "correction")
    }

    private func seance(_ id: String = "s", velo: Bool = true, fin: Double = 100) -> LogItem {
        var l = LogItem(id: id, date: "2026-10-04", day: "jeu", week: "A", entries: [Entry(ex: "rowing", fmt: "37", kg: 40, ok: true, step: 0, res: "ok")])
        if velo {
            var v = Entry(ex: "velo", fmt: "cardio", kg: 0, ok: true, step: 1, res: "ok")
            v.mins = 20
            l.entries.append(v)
        }
        l.start = t0; l.end = t0.addingTimeInterval(fin * 60)
        return l
    }
    private func ligne(_ plage: DateInterval, pauses: [DateInterval] = [], _ kcal: [(DateInterval, Double)], affiche: Double? = nil, estimee: Bool = true, log: String = "s") -> LigneSante {
        LigneSante(id: UUID(), logId: log, debut: plage.start, fin: plage.end, pauses: pauses, affiche: affiche ?? kcal.reduce(0) { $0 + $1.1 },
                   mesures: kcal.map { MesureSante(id: UUID(), plage: $0.0, kcal: $0.1, estimee: estimee) })
    }

    // MARK: Repérage et nouveau chiffre

    /// Une seule mesure par-dessus la pause du vélo : Santé en retirait une part, la somme écrite était juste
    func testMesureParDessusUnePause() throws {
        let x = ligne(p(0, 100), pauses: [p(40, 60)], [(p(0, 100), 600)], affiche: 480)
        let c = try XCTUnwrap(Sante.correction(x, seance(), velos: [p(40, 60)]))
        XCTAssertEqual(c.kcal, 600); XCTAssertEqual(c.kcalAvant, 480)
        XCTAssertEqual(c.moments, [p(0, 40), p(60, 100)])
        XCTAssertFalse(c.dureeChange)
        XCTAssertTrue(c.velo)
    }

    /// Vélo de fin compté dans la musculation : sa part et sa durée s'en vont
    func testVeloCompteDansLaMusculation() throws {
        let x = ligne(p(0, 100), [(p(0, 100), 700)])
        for velos in [[p(80, 100)], []] {   // dans Santé, ou connu seulement par la séance
            let c = try XCTUnwrap(Sante.correction(x, seance(), velos: velos))
            XCTAssertEqual(c.kcal, 560, "700 × 80 / 100")
            XCTAssertEqual([c.duree, c.dureeAvant], [4800, 6000])
            XCTAssertEqual(c.moments, [p(0, 80)])
            XCTAssertTrue(c.dureeChange && c.velo)
        }
    }

    func testPauseDInactiviteEtPauseHorsPlage() throws {
        var l = seance(velo: false)
        l.coupures = [Coupure(s: p(30, 50).start, e: p(30, 50).end), Coupure(s: p(200, 220).start, e: p(200, 220).end)]
        l.live = true
        let c = try XCTUnwrap(Sante.correction(ligne(p(0, 100), [(p(0, 100), 500)]), l, velos: []), "une séance en direct aussi")
        XCTAssertEqual(c.moments, [p(0, 30), p(50, 100)])
        XCTAssertEqual(c.kcal, 400)
        XCTAssertFalse(c.velo)
    }

    func testLignesLaisseesTranquilles() {
        let l = seance()
        XCTAssertNil(Sante.correction(ligne(p(0, 100), pauses: [p(40, 60)], [(p(0, 40), 300), (p(60, 100), 300)]), l, velos: [p(40, 60)]), "écrite juste")
        XCTAssertNil(Sante.correction(ligne(p(0, 80), [(p(0, 80), 560)]), l, velos: [p(80, 100)]), "vélo à côté")
        XCTAssertNil(Sante.correction(ligne(p(0, 100), [(p(0, 100), 700)], estimee: false), l, velos: []), "mesurée par une montre")
        XCTAssertNil(Sante.correction(ligne(p(0, 100), [(p(0, 100), 700)], affiche: 900), l, velos: []), "d'autres calories que les nôtres")
        XCTAssertNil(Sante.correction(ligne(p(0, 100), []), l, velos: []), "sans calories : c'est « Compléter »")
        XCTAssertNil(Sante.correction(ligne(p(0, 100), [(p(0, 100), 500)]), seance(velo: false), velos: []))
        let a = ligne(p(0, 100), [(p(0, 100), 700)]), b = ligne(p(0, 100), [(p(0, 100), 700)])
        XCTAssertEqual(Sante.corrections([a], velos: [:]) { _ in l }.map(\.id), [a.id])
        XCTAssertTrue(Sante.corrections([a, b], velos: [:]) { _ in l }.isEmpty, "deux lignes pour une séance : on n'y touche pas")
        XCTAssertTrue(Sante.corrections([a], velos: [:]) { _ in nil }.isEmpty, "séance supprimée")
    }

    // MARK: Écriture

    private func depart() -> (FauxSante, CorrectionSante, LigneSante, LogItem) {
        let l = seance(), x = ligne(p(0, 100), pauses: [p(30, 40)], [(p(0, 100), 900)], affiche: 810), voisine = ligne(p(3000, 3060), [(p(3000, 3060), 300)], log: "autre")
        let f = FauxSante(lignes: [x, voisine], velos: ["s": [p(80, 100)]])
        return (f, Sante.correction(x, l, velos: [p(80, 100)])!, x, l)
    }
    private func lignes(_ f: FauxSante) -> [LigneSante] { f.contenu().filter { $0.logId == "s" } }

    func testCorrectionComplete() async {
        let (f, c, _, l) = depart()
        let i = await Sante.corriger(c, f, log: { $0 == "s" ? l : nil }, d, attente: 0)
        XCTAssertEqual(i, .corrigee)
        XCTAssertEqual(lignes(f).count, 1)
        XCTAssertTrue(Sante.juste(lignes(f)[0], c))
        XCTAssertEqual(f.objets.count, c.moments.count + 1, "ni reste de l'ancienne, ni celle d'une autre séance en moins")
        XCTAssertNil(Sante.correctionEnCours(d))
        XCTAssertTrue(Sante.corrections(f.contenu(), velos: f.velos) { $0 == "s" ? l : nil }.isEmpty, "corrigée une fois pour toutes")
    }

    /// L'app meurt après k opérations, puis se rouvre
    func testCoupureAChaqueEtape() async {
        for k in 0..<12 {
            let (f, c, x, l) = depart()
            let log: (String) -> LogItem? = { $0 == "s" ? l : nil }
            f.reste = k
            _ = await Sante.corriger(c, f, log: log, d, attente: 0)
            let coupe = lignes(f)
            XCTAssertTrue(coupe.contains(x) || coupe.contains { Sante.juste($0, c) }, "coupure \(k) : toujours une ligne entière")
            f.reste = .max
            _ = await Sante.reprendre(f, log: log, d, attente: 0)
            XCTAssertNil(Sante.correctionEnCours(d), "coupure \(k)")
            let apres = lignes(f)
            XCTAssertEqual(apres.count, 1, "coupure \(k) : une seule ligne")
            XCTAssertTrue(apres[0] == x || Sante.juste(apres[0], c), "coupure \(k)")
            XCTAssertEqual(f.objets.count, apres[0].mesures.count + 1, "coupure \(k) : aucune mesure orpheline")
            if apres[0] == x {
                let i = await Sante.corriger(c, f, log: log, d, attente: 0)
                XCTAssertEqual(i, .corrigee, "coupure \(k) : recommencée")
                XCTAssertEqual(lignes(f).count, 1)
            }
        }
    }

    func testCopieFausseOuInvisible() async {
        var (f, c, x, l) = depart()
        f.facteur = 0.8
        var i = await Sante.corriger(c, f, log: { [l] _ in l }, d, attente: 0)
        XCTAssertEqual(i, .intacte)
        XCTAssertEqual(lignes(f), [x], "la copie fausse part, l'ancienne reste")
        XCTAssertEqual(f.objets.count, 2)
        (f, c, x, l) = depart()
        f.cachees = true
        i = await Sante.corriger(c, f, log: { [l] _ in l }, d, attente: 0)
        XCTAssertEqual(i, .enAttente)
        XCTAssertTrue(f.contenu().contains(x), "copie pas encore lisible : l'ancienne reste")
        f.cachees = false
        let r = await Sante.reprendre(f, log: { [l] _ in l }, d, attente: 0)
        XCTAssertEqual(r, .corrigee)
        XCTAssertEqual(lignes(f).count, 1)
    }

    func testSeanceChangeeOuSupprimee() async {
        let (f, c, x, l) = depart()
        var autre = l
        autre.coupures = [Coupure(s: p(10, 20).start, e: p(10, 20).end)]
        let i = await Sante.corriger(c, f, log: { [autre] _ in autre }, d, attente: 0)
        XCTAssertEqual(i, .intacte, "la séance n'est plus celle de l'écran")
        XCTAssertEqual(lignes(f), [x])
        // Supprimée pendant la copie : la copie ne reste pas
        var lus = 0
        _ = await Sante.corriger(c, f, log: { [l] id in lus += id == "s" ? 1 : 0; return lus > 1 ? nil : l }, d, attente: 0)
        XCTAssertFalse(lignes(f).contains { $0.copieDe != nil })
        XCTAssertNil(Sante.correctionEnCours(d))
    }
}

/// Santé en mémoire : chaque objet écrit ou retiré compte pour une opération, tout échoue quand il n'en reste plus
@MainActor
private final class FauxSante: CoffreSante {
    struct Mesure { let m: MesureSante; var ligne: UUID?; let copieDe: UUID? }
    private var entrainements: [LigneSante] = []
    var objets: [Mesure] = []
    let velos: [String: [DateInterval]]
    var reste = Int.max
    /// Santé garde moins que ce qui a été écrit
    var facteur = 1.0
    /// Copies écrites mais pas encore lisibles
    var cachees = false

    init(lignes: [LigneSante], velos: [String: [DateInterval]]) {
        entrainements = lignes
        objets = lignes.flatMap { x in x.mesures.map { Mesure(m: $0, ligne: x.id, copieDe: nil) } }
        self.velos = velos
    }

    /// Comme Santé : d'une mesure, la part qui tombe pendant une pause n'est pas affichée
    func contenu() -> [LigneSante] {
        entrainements.map { x in
            let m = objets.filter { $0.ligne == x.id }.map(\.m)
            var affiche = 0.0
            for y in m {
                let actif: Double = Sante.actives(y.plage.start, y.plage.end, sans: x.pauses).reduce(0) { $0 + $1.duration }
                affiche += y.kcal * actif / y.plage.duration
            }
            return LigneSante(id: x.id, logId: x.logId, debut: x.debut, fin: x.fin, pauses: x.pauses, affiche: affiche, mesures: m, copieDe: x.copieDe)
        }
    }

    private func operation() -> Bool {
        guard reste > 0 else { return false }
        if reste != .max { reste -= 1 }
        return true
    }
    func lire() async -> (muscu: [LigneSante], velos: [String: [DateInterval]])? {
        reste > 0 ? (contenu().filter { !cachees || $0.copieDe == nil }, velos) : nil
    }
    func mesures(copieDe id: UUID) async -> [UUID]? { reste > 0 ? objets.filter { $0.copieDe == id }.map(\.m.id) : nil }

    func copier(_ c: CorrectionSante) async -> Bool {
        let id = UUID()
        for m in c.moments {
            guard operation() else { return false }
            objets.append(Mesure(m: MesureSante(id: UUID(), plage: m, kcal: c.kcal * facteur * m.duration / c.duree, estimee: true), ligne: nil, copieDe: c.id))
        }
        guard operation() else { return false }
        for i in objets.indices where objets[i].copieDe == c.id && objets[i].ligne == nil { objets[i].ligne = id }
        let pauses = zip(c.moments, c.moments.dropFirst()).map { DateInterval(start: $0.end, end: $1.start) }
        entrainements.append(LigneSante(id: id, logId: c.logId, debut: c.debut, fin: c.fin, pauses: pauses, affiche: 0, mesures: [], copieDe: c.id))
        return true
    }

    func retirer(_ ids: [UUID]) async -> Bool {
        for id in ids {
            guard entrainements.contains(where: { $0.id == id }) || objets.contains(where: { $0.m.id == id }) else { continue }
            guard operation() else { return false }
            entrainements.removeAll { $0.id == id }
            objets.removeAll { $0.m.id == id }
        }
        return true
    }
}
