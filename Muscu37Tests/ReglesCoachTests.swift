import XCTest
@testable import Muscu37

/// Règles du coach vérifiées jusque-là par le robot : barre des séries, compte, étape arrêtée, charges d'approche
@MainActor
final class ReglesCoachTests: XCTestCase {
    private var s: Store { Store.shared }
    private var e: CoachEngine { CoachEngine.shared }
    private var garde = DataFile()
    private var tempo: [String: [Double]] = [:]
    private var auto: Any?

    override func setUp() async throws {
        garde = s.data
        tempo = Tempo.echantillons()
        auto = UserDefaults.standard.object(forKey: "auto37")
        s.data = DataFile()
        s.applyProgram()
        Tempo.auto = false
        Tempo.remplacer([:])
    }
    override func tearDown() async throws {
        if e.active { e.quit() }
        e.finished = nil
        s.data = garde
        s.applyProgram()
        s.save()
        Tempo.remplacer(tempo)
        UserDefaults.standard.set(auto, forKey: "auto37")
    }

    /// Barre des séries : aller à la 5e, la finir, la recommencer, revenir à la 1re, puis le rond « 5 »
    func testAllerRefaireSerie() throws {
        e.start(day: "lun", week: "A", block: 1, warm: false)
        let cases = e.seriesIndices
        XCTAssertEqual(cases.count, 20, "Une case par série, sans les repos")
        XCTAssertEqual(e.currentSeries, cases[0])
        e.jump(to: cases[4])
        XCTAssertEqual(e.currentSeries, cases[4])
        XCTAssertEqual(e.step?.reps, 7)
        XCTAssertTrue(e.faites.isEmpty, "Séries sautées : pas « Faites »")
        e.advance()
        XCTAssertTrue(e.isRest)
        XCTAssertEqual(e.faites, [cases[4]])
        e.jump(to: cases[4])
        XCTAssertFalse(e.isRest)
        XCTAssertEqual(e.currentSeries, cases[4], "Recommencer : retour à la 5e série")
        // Série en cours touchée : elle repart, sans changer de place
        e.restart()
        XCTAssertEqual(e.at, cases[4])
        e.advance()
        XCTAssertEqual(e.seriesFinies, 1, "Refaite : comptée une fois")
        e.jump(to: cases[0])
        XCTAssertEqual(e.currentSeries, cases[0])
        XCTAssertEqual([3, 4, 5, 6, 7].map { e.cycleStep(reps: $0) }, cases.prefix(5).map(Optional.some))
        e.jump(to: try XCTUnwrap(e.cycleStep(reps: 5)))
        XCTAssertEqual(e.step?.reps, 5)
        XCTAssertEqual(e.currentSeries, cases[2])
    }

    /// En-tête et repos : « 0/8 », rien de plus pour une série sautée, « 1/8 » après « Fait » ; le repos annonce la série suivante
    func testCompteDesSeries() {
        func compte(_ n: Int) -> String { String(localized: "\(n)/\(8) séries") }
        e.start(day: "lun", week: "A", block: 0, warm: false)
        let b = P.day("lun").blocks("A")[0]
        XCTAssertEqual(e.compte, compte(0))
        e.advance(timed: false)
        XCTAssertTrue(e.isRest)
        XCTAssertEqual(e.compte, compte(0), "Série sautée : pas comptée")
        XCTAssertEqual(e.nextWork?.ex, b.ex[1])
        XCTAssertEqual(e.nextWork?.label, String(localized: "Série \(1)/\(4) · \("5") rép."))
        XCTAssertEqual(s.startKg(b.ex[1], "4×5"), P.defaults[b.ex[1]])
        e.skipRest()
        e.advance()
        XCTAssertEqual(e.compte, compte(1))
        e.jump(to: e.at - 1)
        XCTAssertEqual(e.compte, compte(1), "Revenir en arrière ne retire rien")
        e.advance()
        XCTAssertEqual(e.compte, compte(1), "Refaite : comptée une fois")
    }

    /// « Je n'y arrive plus » après une série des deux jambes : « En partie » pour les fentes, « Non fait » pour les mollets
    func testArreterLEtapeNoteCeQuiEstFait() {
        Tempo.auto = true
        e.start(day: "mar", week: "A", block: 2, warm: false)
        let b = P.day("mar").blocks("A")[2]
        XCTAssertEqual(b.ex, ["fentesHack", "molletsSuperSquat"])
        XCTAssertTrue(e.calibWait)
        e.calibSkip()
        e.advance()
        XCTAssertEqual(e.step?.cote, .droite)
        XCTAssertTrue(e.changement)
        e.advance()
        XCTAssertTrue(e.isRest)
        e.skipRest()
        e.stopStep()
        XCTAssertFalse(e.active)
        XCTAssertEqual(e.finished, 2, "La fiche de fin s'ouvre sur cette étape")
        let d = s.draft("mar", "A")
        XCTAssertEqual(StepFeelSheet.propose(b.ex[0], b, index: 2, d), ExRes(state: "part", last: [3]))
        XCTAssertEqual(StepFeelSheet.propose(b.ex[1], b, index: 2, d), ExRes(state: "skip"))
    }

    /// Le tempo n'est demandé qu'une fois en tout ; un exercice nouveau part au rythme de sa partie du corps, corrigé d'un toucher
    func testTempoDemandeUneSeuleFois() {
        Tempo.auto = true
        Tempo.remplacer(["legExt": [3.0]])
        defer { Tempo.reinitialiser() }
        XCTAssertFalse(Tempo.vierge)
        e.start(day: "mar", week: "A", block: 2, warm: false)
        XCTAssertFalse(e.calibWait, "un autre exercice est déjà chronométré")
        e.startAuto()
        XCTAssertEqual(Tempo.secondes("fentesHack"), 3, accuracy: 0.001, "le rythme des jambes")
        Tempo.corriger("fentesHack", plusVite: false)   // rien d'appris : il part du rythme supposé
        XCTAssertEqual(Tempo.secondes("fentesHack"), 3.45, accuracy: 0.001)
        Tempo.corriger("fentesHack", plusVite: true)
        XCTAssertEqual(Tempo.secondes("fentesHack"), 3.0, accuracy: 0.01, "un toucher de chaque : retour au départ")
        XCTAssertEqual(Tempo.secondes("legExt"), 3, "l'autre exercice ne bouge pas")
    }

    /// Tempo déjà appris : corrigé à chaque repos ; une série finie toute seule n'apprend rien, sauf après « +5 s »
    func testTempoCorrigeAChaqueRepos() throws {
        Tempo.auto = true
        Tempo.remplacer(["fentesHack": [3.0]])
        e.start(day: "mar", week: "A", block: 2, warm: false)
        XCTAssertNil(e.tempoAuRepos, "pas pendant la série")
        let n = try XCTUnwrap(e.step?.reps)
        e.startAuto()
        e.advance(seule: true)
        while e.step?.work == true { e.startAuto(); e.advance(seule: true) }
        XCTAssertTrue(e.isRest)
        XCTAssertEqual(e.tempoAuRepos, "fentesHack")
        XCTAssertEqual(Tempo.echantillons()["fentesHack"], [3.0], "finie toute seule : rien d'appris")
        e.advance()
        XCTAssertNil(e.tempoAuRepos)
        e.startAuto()
        e.addTime(5)
        e.advance(seule: true)
        XCTAssertEqual(Tempo.echantillons()["fentesHack"]?.count, 2, "« +5 s » : plus lent, donc appris")
        XCTAssertGreaterThan(Tempo.secondes("fentesHack"), 3, "série de \(n)")
        for _ in 0..<12 { Tempo.corriger("fentesHack", plusVite: false) }
        XCTAssertEqual(Tempo.secondes("fentesHack"), 8)
        Tempo.corriger("fentesHack", plusVite: true)
        XCTAssertEqual(Tempo.secondes("fentesHack"), 8 * 0.87, accuracy: 0.001, "au maximum, « Plus vite » agit dès le premier toucher")
    }

    /// Le réglage « − / + » ne s'ajoute qu'une fois, et 3 séries suffisent pour changer de tempo
    func testTempoSuitLesDernieresSeries() {
        var t = ["curlBarre": [Double](repeating: 3.4, count: 30)]
        for _ in 0..<3 { Tempo.noter("curlBarre", secondes: 9, reps: 3, dans: &t) }
        XCTAssertEqual(Tempo.secondes("curlBarre", t, ajuste: 0), 3, accuracy: 0.001)
        var a = ["curlBarre": [3.4]]
        for _ in 0..<20 { Tempo.noter("curlBarre", secondes: Tempo.duree("curlBarre", reps: 5, a, ajuste: 0.5), reps: 5, ajuste: 0.5, dans: &a) }
        XCTAssertEqual(Tempo.secondes("curlBarre", a, ajuste: 0.5), 3.9, accuracy: 0.001, "aucune dérive")
    }

    /// Étape de Force : la charge changée coach réduit change les charges d'approche ; le chrono d'échauffement monte
    func testChargesDApprocheSuiventLaCharge() throws {
        e.start(day: "lun", week: "A", block: 0, warm: true)
        XCTAssertTrue(e.inWarmup)
        func ligne(_ a: String, _ b: String, _ c: String) -> String {
            String(localized: "\(P.name("devInc")) : 10 rép. à \(a) kg, 6 à \(b) kg, 3 à \(c) kg")
        }
        XCTAssertTrue(e.warmTips.contains(ligne(nf(7.5), nf(12.5), nf(15))), "20 kg au départ : \(e.warmTips)")
        e.minimized = true
        var d = s.draft("lun", "A")
        d.kg["devInc|4×5"] = 50
        s.setDraft(d, "lun", "A")
        XCTAssertTrue(e.warmTips.contains(ligne("20", "30", "40")), "\(e.warmTips)")
        let fin = try XCTUnwrap(e.end)
        XCTAssertEqual(e.chrono(fin.addingTimeInterval(-3600)), 0, accuracy: 1)
        XCTAssertEqual(e.chrono(fin.addingTimeInterval(-3535)), 65, accuracy: 1, "Il monte (mini-barre comprise)")
    }
}
