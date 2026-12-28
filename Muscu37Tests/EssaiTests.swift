import SwiftUI
import XCTest
@testable import Muscu37

/// Essai guidé : ses écrans, et surtout rien d'enregistré
extension ImagesTests {
    func testEcransDeLEssai() throws {
        for (p, nom) in [(Essai.Phase.proposition, "essai-1"), (.serie, "essai-2"), (.repos, "essai-3"), (.ressenti, "essai-4"), (.suivante, "essai-5"), (.fin, "essai-6"), (.bilan, "essai-7")] {
            verifier(try fige(EssaiView(phase: p) {}), nom)
        }
    }

    func testBulleDeLEssai() throws {
        let essai = Essai.shared
        addTeardownBlock { @MainActor in essai.aller(nil) }
        let avant = try JSONEncoder().encode(s.data)
        essai.aller(.accueil)
        let x = try fige(TodayView())
        x.jusqua("la bulle montre « Démarrer »") { x.element("essai-demarrer") != nil }
        verifier(x, "essai-accueil", masques: [CGRect(x: 14, y: 60, width: 290, height: 24)])
        x.toucher("essai-demarrer")
        XCTAssertEqual(essai.phase, .serie, "l'essai, jamais la vraie séance")
        XCTAssertFalse(e.active)
        while essai.phase != nil { essai.suite() }
        XCTAssertEqual(try JSONEncoder().encode(s.data).count, avant.count, "rien n'a bougé dans les données")
    }

    func testPropositionDeLEssai() {
        let essai = Essai.shared, d = UserDefaults.standard, avant = d.object(forKey: "essaiPropose")
        essai.actif = true
        d.removeObject(forKey: "essaiPropose")
        addTeardownBlock { @MainActor in essai.actif = false; essai.aller(nil); d.set(avant, forKey: "essaiPropose") }
        essai.proposer(si: false)
        XCTAssertNil(essai.phase, "quelque chose est en cours : ce sera à la prochaine ouverture")
        essai.proposer(si: true)
        XCTAssertEqual(essai.phase, .proposition)
        essai.aller(nil)
        essai.proposer(si: true)
        XCTAssertNil(essai.phase, "une seule fois")
        XCTAssertEqual(EssaiView.bilan.gain, 40)
        XCTAssertFalse(EssaiView.bilan.niveauAtteint)
    }
}
