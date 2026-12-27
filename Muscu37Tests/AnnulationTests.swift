import XCTest
@testable import Muscu37

/// Annuler une suppression ou une restauration, au bouton ou d'un coup sec
@MainActor
final class AnnulationTests: XCTestCase {
    private func coup(_ xs: [Double], y: Double = 0) -> Bool {
        var c = CoupSec(), oui = false
        for (i, x) in xs.enumerated() where c.lire(x: x, y: y, z: 0, t: 1 + Double(i) * 0.02) { oui = true }
        return oui
    }

    func testCoupSec() {
        XCTAssertTrue(coup([0, -0.8, -1.8, -2.2, -0.9, 0.4, 1.4, 0.8, 0]), "Vers la gauche, arrêt net")
        XCTAssertFalse(coup([0, 0.8, 1.8, 2.2, 0.9, -0.4, -1.8, -1.4, 0, 0.8]), "Vers la droite")
        XCTAssertFalse(coup([0, -0.3, -0.6, -0.5, 0, 0.4, 0.6, 0.3]), "Un geste doux")
        XCTAssertFalse(coup([0, -1.5, -1.8, 0, 1.4], y: 2), "Téléphone posé ou secoué de haut en bas")
        XCTAssertFalse(coup([-1.8] + Array(repeating: 0, count: 30) + [1.2]), "Deux mouvements séparés")
    }

    func testAnnuler() throws {
        let s = Store.shared, avant = s.data, ui = UIState()
        addTeardownBlock { @MainActor in s.data = avant; s.applyProgram() }
        s.data.program = nil; s.data.drafts = [:]; s.data.abandon = nil; s.applyProgram()
        let ex = P.day("lun").blocks("A").map(\.ex)
        func retirer() {
            ui.annulable("Étape retirée", s) { s.editer("lun", week: "A") { p, _ in for x in ex[2] { Edition.retirer(x, de: P.day("lun").blocks("A")[2].id, &p, jour: nil) } } }
        }
        retirer()
        XCTAssertEqual(P.day("lun").blocks("A").count, ex.count - 1)
        ui.annuler(s)
        XCTAssertEqual(P.day("lun").blocks("A").map(\.ex), ex, "L'étape revient à sa place")
        XCTAssertNil(ui.annulation)
        // Une charge changée entre-temps : annuler ne l'efface pas
        retirer()
        s.charge(ex[0][0], "4×5", "lun", "A").wrappedValue = 42.5
        ui.annuler(s)
        XCTAssertEqual(P.day("lun").blocks("A").count, ex.count - 1)
        XCTAssertEqual(s.draft("lun", "A").kg[ex[0][0] + "|4×5"], 42.5)
    }
}
