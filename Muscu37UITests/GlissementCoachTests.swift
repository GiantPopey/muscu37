import XCTest

/// Glisser change de page depuis n'importe où (signalé le 31/12) : dessin, grand chiffre, ronds, charge, chrono et boutons,
/// en marche comme en pause, dans les deux sens, sans jamais mettre en pause ni reprendre
final class GlissementCoachTests: RobotTestCase {
    private func lancer(_ extra: [String] = []) {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"] + extra
        app.launch()
        lancerEtape(1)
        XCTAssertTrue(app.buttons["bord-suivant"].waitForExistence(timeout: 8))
    }
    private func page() -> Int { Int(app.buttons["bord-suivant"].value as? String ?? "") ?? -1 }
    private func attendre(_ n: Int, _ quoi: String, file: StaticString = #filePath, line: UInt = #line) {
        let ok = NSPredicate { _, _ in self.page() == n }
        let r = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: ok, object: nil)], timeout: 8)
        XCTAssertEqual(r, .completed, "\(quoi) : page \(page()) au lieu de \(n)", file: file, line: line)
    }
    /// Doigt posé au milieu de l'écran, à la hauteur `y` (0 en haut, 1 en bas)
    private func glisser(_ dx: CGFloat, y: CGFloat) {
        let p = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y))
        p.press(forDuration: 0.05, thenDragTo: p.withOffset(CGVector(dx: dx, dy: 0)))
    }
    private var pause: XCUIElement { app.buttons["pause"] }
    private var reprendre: XCUIElement { app.buttons["reprendre-serie"] }

    func testGlisserDepuisLeCentre() {
        lancer()
        XCTAssertTrue(app.buttons["fait"].exists)
        // Dessin, nom et grand chiffre, ronds 3-7, charge, « Fait » ; puis, au repos, la même hauteur (chrono, « + 15 s », « Passer le repos »)
        for y in [0.26, 0.42, 0.53, 0.6, 0.92] as [CGFloat] {
            glisser(-170, y: y)
            attendre(1, "Série, glisser à gauche à y=\(y)")
            XCTAssertEqual(pause.label, "Pause", "Le repos court")
            glisser(170, y: y)
            attendre(0, "Repos, glisser à droite à y=\(y)")
            XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 5))
        }
        // Repos : trop court, la page revient et le chrono continue
        glisser(-170, y: 0.42)
        attendre(1, "Vers le repos")
        glisser(-60, y: 0.5)
        attendre(1, "Glissement trop court")
        XCTAssertEqual(pause.label, "Pause", "Un glissement ne met jamais en pause")
        // En pause : le chrono touché, puis glissé
        pause.tap()
        XCTAssertEqual(pause.label, "Reprendre")
        // Hors du chrono aussi : le titre reprend, le bas de la page remet en pause
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier == 'pause' AND label == 'Pause'")).firstMatch.waitForExistence(timeout: 5))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.66)).tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier == 'pause' AND label == 'Reprendre'")).firstMatch.waitForExistence(timeout: 5))
        glisser(-60, y: 0.5)
        attendre(1, "Glissement trop court, en pause")
        XCTAssertEqual(pause.label, "Reprendre", "Un glissement ne reprend pas non plus")
        shot("glisser-01-repos-en-pause")
        glisser(-170, y: 0.5)
        attendre(2, "Repos en pause, glisser à gauche")
        glisser(170, y: 0.5)
        attendre(1, "Retour au repos")
        XCTAssertEqual(pause.label, "Pause")
    }

    func testGlisserUneSerieAutomatique() {
        lancer(["-auto37"])
        let etalonnage = app.buttons["etalonnage-passer"]
        etalonnage.tap()
        let depart = app.descendants(matching: .any)["decompte-depart"].firstMatch, reps = app.staticTexts["repetitions"]
        // La série part, avec du temps devant elle ; jamais finie, elle propose encore l'étalonnage
        let partir = {
            if etalonnage.waitForExistence(timeout: 2) { etalonnage.tap() }
            XCTAssertTrue(depart.waitForExistence(timeout: 8), "Décompte de départ")
            self.app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.66)).tap()
            XCTAssertTrue(reps.waitForExistence(timeout: 8))
            for _ in 0..<4 { self.app.buttons["plus-5"].tap() }
        }
        XCTAssertTrue(depart.waitForExistence(timeout: 8))
        shot("glisser-02-decompte")
        glisser(-170, y: 0.4)
        attendre(1, "Pendant le décompte, glisser à gauche")
        glisser(170, y: 0.4)
        attendre(0, "Retour à la série")
        for y in [0.26, 0.5] as [CGFloat] {
            partir()
            glisser(60, y: y)
            attendre(0, "Glissement sans page avant")
            XCTAssertFalse(reprendre.exists, "Un glissement ne met jamais en pause (y=\(y))")
            glisser(-170, y: y)
            attendre(1, "Série en marche, glisser à gauche à y=\(y)")
            XCTAssertEqual(pause.label, "Pause")
            glisser(170, y: y)
            attendre(0, "Repos, glisser à droite à y=\(y)")
        }
        // Toucher le bonhomme, puis le grand chiffre
        partir()
        shot("glisser-03-serie")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.26)).tap()
        XCTAssertTrue(reprendre.waitForExistence(timeout: 8), "Toucher le bonhomme met en pause")
        XCTAssertTrue(app.buttons["serie-finie"].exists)
        shot("glisser-04-serie-en-pause")
        glisser(60, y: 0.5)
        attendre(0, "Glissement trop court, en pause")
        XCTAssertTrue(reprendre.exists && !depart.exists, "La pause tient")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(depart.waitForExistence(timeout: 8), "Toucher le grand chiffre reprend")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.66)).tap()
        XCTAssertTrue(app.buttons["serie-finie"].waitForExistence(timeout: 8))
        XCTAssertFalse(reprendre.exists)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(reprendre.waitForExistence(timeout: 8), "Toucher le grand chiffre met en pause")
        // Les muscles restent à portée
        app.buttons["muscles-serie"].tap()
        XCTAssertTrue(app.buttons["fermer"].waitForExistence(timeout: 8))
        shot("glisser-05-muscles")
        app.buttons["fermer"].tap()
        XCTAssertTrue(reprendre.waitForExistence(timeout: 8))
        glisser(-170, y: 0.3)
        attendre(1, "Série en pause, glisser à gauche")
        XCTAssertEqual(pause.label, "Pause", "Le repos court")
        glisser(170, y: 0.5)
        attendre(0, "Retour")
    }
}
