import SwiftUI
import XCTest
@testable import Muscu37

/// Bords et glissements du coach, sans écran : les décisions de `Geste` rejouées sur le vrai moteur.
/// Le robot garde le toucher simple, le glissement horizontal, les touchers alternés et le doigt qui bouge un peu.
@MainActor
final class CoachGestesTests: XCTestCase {
    private var s: Store { Store.shared }
    private var e: CoachEngine { CoachEngine.shared }
    private var garde = DataFile()
    // Mêmes états que CoachView : page qui tourne, file d'attente, sens du geste
    private var enVol: Bool?
    private var file: [Bool] = []
    private var sens: Bool?

    override func setUp() async throws {
        garde = s.data
        s.data = DataFile()
        s.applyProgram()
        e.start(day: "lun", week: "A", block: 0, warm: false)
        XCTAssertEqual(e.at, 0)
        XCTAssertGreaterThan(e.steps.count, 12)
    }
    override func tearDown() async throws {
        e.quit()
        s.data = garde
        s.applyProgram()
        s.save()
    }

    /// Un doigt sur un bord : ses positions successives, puis il se lève (ou le système interrompt le geste).
    /// `depuis` : secondes écoulées depuis que la page en cours a commencé à tourner
    private func doigt(_ forward: Bool, _ positions: [CGSize] = [.zero], leve: Bool = true, depuis: TimeInterval = 0.05) {
        for t in positions where Geste.suit(t, sens: &sens) && sens == nil { sens = Geste.horizontal(t) }
        guard leve, let fin = positions.last, Geste.toucher(fin) else { return }
        sens = nil
        var enCours = enVol != nil
        if Geste.accepte(forward, enCours: &enCours, depuis: depuis, file: &file, possible: e.target(forward: forward) != nil) { enVol = forward }
    }
    /// Les animations se terminent : la page change, puis la file est rejouée
    private func finir() {
        while let f = enVol {
            e.tourner(forward: f)
            enVol = Geste.suivant(&file, possible: e.suite)
        }
        XCTAssertEqual(file, [])
    }

    func testRetourEnGlissant() {
        XCTAssertFalse(Geste.ferme(40, vitesse: 100), "un petit glissement ne ferme rien")
        XCTAssertTrue(Geste.ferme(120, vitesse: 0), "assez loin")
        XCTAssertTrue(Geste.ferme(40, vitesse: 900), "lancé vite")
        XCTAssertFalse(Geste.ferme(10, vitesse: 900), "un simple frôlement")
    }

    /// testToutLeLongDesBandes : 56 pt de large sur toute la hauteur ; 10 pages en avant, 6 en arrière, une par toucher
    func testBandesEtPagesUneParUne() {
        for f in [true, false] {
            let bande = UIHostingController(rootView: CoachView().edge(forward: f)).sizeThatFits(in: CGSize(width: 390, height: 500))
            XCTAssertEqual(bande.width, 56, accuracy: 0.5)
            XCTAssertEqual(bande.height, 500, accuracy: 0.5)
        }
        for n in 1...10 { doigt(true); finir(); XCTAssertEqual(e.at, n) }
        for n in (4...9).reversed() { doigt(false); finir(); XCTAssertEqual(e.at, n) }
    }

    /// testTouchersRapides : les touchers faits pendant qu'une page tourne comptent tous
    func testTouchersRapides() {
        doigt(true); doigt(true)
        XCTAssertEqual(file, [true], "Le 2e attend son tour")
        finir()
        XCTAssertEqual(e.at, 2)
        doigt(false); doigt(false); finir()
        XCTAssertEqual(e.at, 0)
        for _ in 0..<3 { doigt(true) }
        finir()
        XCTAssertEqual(e.at, 3)
    }

    /// testLongueSerieRapidePuisDeuxDoigts : 12 touchers, un geste interrompu, puis une animation jamais terminée : les bords répondent toujours
    func testLongueSerieGesteInterrompuEtDeblocage() {
        for _ in 0..<12 { doigt(true) }
        finir()
        XCTAssertEqual(e.at, 12)
        // Interrompu en plein glissement : le sens reste posé, le geste suivant l'oublie
        doigt(true, [.zero, CGSize(width: -30, height: 0)], leve: false)
        XCTAssertEqual(sens, true)
        XCTAssertFalse(Geste.suit(.zero, sens: &sens))
        XCTAssertFalse(Geste.suit(CGSize(width: 5, height: 0), sens: &sens), "Un toucher, pas la suite du glissement")
        doigt(true); finir()
        XCTAssertEqual(e.at, 13)
        doigt(false); finir()
        XCTAssertEqual(e.at, 12)
        // Animation jamais terminée : avant une demi-seconde on attend, après on débloque et la file est vidée
        enVol = true
        doigt(true, depuis: 0.4)
        XCTAssertEqual(file, [true])
        doigt(false, depuis: 0.6)
        XCTAssertEqual(file, [])
        XCTAssertEqual(enVol, false, "Le toucher repart tout de suite")
        finir()
        XCTAssertEqual(e.at, 11)
    }

    /// testAppuiLong : un doigt posé longtemps, qui tremble, fait un seul toucher
    func testAppuiLong() {
        let tremble: [CGSize] = (0..<40).map { CGSize(width: $0 % 3, height: $0 % 4) }
        doigt(true, tremble)
        XCTAssertEqual(file, [])
        finir()
        XCTAssertEqual(e.at, 1)
    }

    /// testRienAvantLaPremierePage : le bord gauche ne fait rien et ne bloque pas le bord droit
    func testRienAvantLaPremierePage() {
        for _ in 0..<3 { doigt(false) }
        XCTAssertNil(enVol)
        XCTAssertEqual(file, [])
        XCTAssertEqual(e.at, 0)
        doigt(true); finir()
        XCTAssertEqual(e.at, 1)
    }

    /// Étape passée en entier (26/12) : après la dernière page, le ressenti s'ouvre et aucune série n'est comptée
    func testLaDernierePageMeneAuRessentiSansCompter() {
        e.jump(to: e.steps.count - 2)
        doigt(true); doigt(true); doigt(true)
        finir()
        XCTAssertEqual(e.at, e.steps.count - 1, "Des touchers rapides s'arrêtent à la dernière page")
        XCTAssertTrue(e.active)
        doigt(true); finir()
        XCTAssertFalse(e.active, "L'étape se termine")
        XCTAssertEqual(e.finished, 0)
        XCTAssertEqual(s.draft("lun", "A").doneSets, 0, "La dernière série n'est pas comptée")
        doigt(false); finir()
        XCTAssertNil(s.data.coach, "Le bord gauche ne rouvre pas un coach fermé")
        e.finished = nil
        // Vélo : le bord droit ne termine pas le minuteur
        e.start(day: "lun", week: "A", block: 5, warm: false)
        XCTAssertTrue(e.step?.isSegment == true)
        doigt(true); finir()
        XCTAssertTrue(e.active)
        XCTAssertEqual(e.at, 0)
    }

    /// testPendantLeReposEtEnPause
    func testPendantLeReposEtEnPause() {
        e.advance()
        XCTAssertTrue(e.isRest)
        doigt(false); finir()
        XCTAssertEqual(e.at, 0)
        doigt(true); finir()
        XCTAssertEqual(e.at, 1)
        XCTAssertTrue(e.isRest)
        e.togglePause()
        XCTAssertTrue(e.isPaused)
        doigt(true); finir()
        XCTAssertEqual(e.at, 2)
        XCTAssertFalse(e.isPaused, "La pause ne suit pas sur la série")
    }

    /// testGlisserVersLeBasDepuisUnBord : 220 pt vers le bas réduisent le coach (seuil 140), sans tourner la page
    func testGlisserVersLeBasDepuisUnBord() {
        let bas = CGSize(width: 0, height: 220)
        doigt(true, [.zero, CGSize(width: 2, height: 20), bas])
        XCTAssertEqual(sens, false, "Sens fixé au début : vers le bas")
        XCTAssertNil(enVol)
        XCTAssertTrue(Geste.reduit(bas.height, prevu: bas))
        XCTAssertFalse(Geste.reduit(110, prevu: CGSize(width: 0, height: 110)), "Trop court : la page revient")
        XCTAssertTrue(Geste.reduit(60, prevu: CGSize(width: 0, height: 450)), "Court mais lancé")
        // Glissement horizontal : mêmes seuils que le robot (250 pt tournent, 40 pt non)
        XCTAssertTrue(Geste.tourne(CGSize(width: -250, height: 0), prevu: .zero))
        XCTAssertFalse(Geste.tourne(CGSize(width: -40, height: 0), prevu: CGSize(width: -40, height: 0)))
        XCTAssertEqual(e.at, 0)
    }

    /// testLeBoutonFaitResteIndependant : « Fait » compte la série, « Passer » mène à la suivante, le bord tourne la page sans rien compter
    func testLeBoutonFaitResteIndependant() {
        e.advance()
        XCTAssertTrue(e.isRest)
        e.skipRest()
        XCTAssertEqual(e.at, 2)
        XCTAssertEqual(e.seriesFinies, 1)
        doigt(true); finir()
        XCTAssertEqual(e.at, 3)
        XCTAssertEqual(e.seriesFinies, 1)
    }
}
