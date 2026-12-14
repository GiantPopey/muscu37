import XCTest

final class ParcoursTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uitest"]
        app.launch()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func scrollTo(_ e: XCUIElement, max: Int = 12) {
        var n = 0
        while !e.isHittable && n < max { app.swipeUp(); n += 1 }
    }

    func testParcoursComplet() {
        // 1. Écran Séance
        app.segmentedControls.buttons["Lun"].tap()
        XCTAssertTrue(app.navigationBars["Lundi"].waitForExistence(timeout: 5))
        shot("01-seance-lundi")

        // 2. Coach : série, repos, passer, quitter
        // Ouvre le coach : réessaie en faisant défiler si le bouton est caché par la barre des minuteurs
        let fait = app.buttons["Fait"]
        XCTAssertTrue(app.buttons["Lancer le coach"].firstMatch.waitForExistence(timeout: 5))
        for _ in 0..<4 {
            let b = app.buttons["Lancer le coach"].firstMatch
            if b.isHittable { b.tap() }
            if fait.waitForExistence(timeout: 3) { break }
            if app.buttons["Arrêter le minuteur"].exists { app.buttons["Arrêter le minuteur"].tap() }
            app.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(fait.exists)
        shot("02-coach-serie")
        fait.tap()
        let passer = app.buttons["Passer le repos"]
        XCTAssertTrue(passer.waitForExistence(timeout: 5))
        sleep(2)
        shot("03-coach-repos")
        passer.tap()
        XCTAssertTrue(fait.waitForExistence(timeout: 5))
        app.buttons["Quitter"].tap()

        // 3. Saisie d'une charge et interrupteur
        app.swipeDown(); app.swipeDown()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.press(forDuration: 1.0)
        if app.menuItems["Select All"].exists { app.menuItems["Select All"].tap() }
        if app.menuItems["Tout sélectionner"].exists { app.menuItems["Tout sélectionner"].tap() }
        field.typeText("22.5")
        if app.toolbars.buttons["OK"].exists { app.toolbars.buttons["OK"].tap() }
        shot("04-saisie-charge")

        // 4. Réglages son et vibrations
        app.buttons["Réglages"].tap()
        let son = app.switches["Son"]
        XCTAssertTrue(son.waitForExistence(timeout: 5))
        shot("05-reglages")

        // 4 bis. Rappels : ajout d'un rappel de pesée toutes les 2 semaines avec date de fin
        app.buttons["Rappels de séance et de pesée"].tap()
        let ajout = app.buttons["Ajouter un rappel de pesée"]
        XCTAssertTrue(ajout.waitForExistence(timeout: 5))
        ajout.tap()
        XCTAssertTrue(app.buttons["Enregistrer"].waitForExistence(timeout: 5))
        let freq = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Chaque semaine' OR label CONTAINS 'Fréquence'")).firstMatch
        if freq.waitForExistence(timeout: 3) { freq.tap() }
        if app.buttons["Toutes les 2 semaines"].waitForExistence(timeout: 3) { app.buttons["Toutes les 2 semaines"].tap() }
        let finSwitch = app.switches["Toujours"]
        if finSwitch.waitForExistence(timeout: 3) { finSwitch.switches.firstMatch.exists ? finSwitch.switches.firstMatch.tap() : finSwitch.tap() }
        shot("05b-rappel-edition")
        app.buttons["Enregistrer"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'à 7:00'")).firstMatch.waitForExistence(timeout: 5))
        shot("05c-rappels")
        app.navigationBars.buttons.element(boundBy: 0).tap()   // retour aux réglages
        app.navigationBars.buttons["OK"].tap()

        // 5. Minuteur manuel (on arrête d'abord un minuteur déjà lancé par un toucher précédent)
        if app.buttons["Arrêter le minuteur"].exists { app.buttons["Arrêter le minuteur"].tap() }
        XCTAssertTrue(app.buttons["15 s"].waitForExistence(timeout: 3))
        app.buttons["15 s"].tap()
        XCTAssertTrue(app.buttons["Arrêter le minuteur"].waitForExistence(timeout: 3))
        shot("06-minuteur")
        app.buttons["Arrêter le minuteur"].tap()

        // 6. Enregistrer la séance
        let fin = app.buttons["Terminer et enregistrer la séance"]
        scrollTo(fin)
        app.swipeUp(); app.swipeUp()          // dégage le bouton de la barre des minuteurs
        fin.tap()
        app.swipeUp()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Séance enregistrée'")).firstMatch.waitForExistence(timeout: 5))
        shot("07-seance-enregistree")

        // 7. Progrès : pesée et graphique
        app.tabBars.buttons["Progrès"].tap()
        let poids = app.textFields["Poids en kg"]
        scrollTo(poids)
        poids.tap()
        poids.typeText("95.4")
        app.buttons["Ajouter"].tap()
        app.swipeDown(); app.swipeDown()
        shot("08-progres")
        app.swipeUp(); app.swipeUp()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'charges notées'")).firstMatch.waitForExistence(timeout: 5))
        shot("09-historique")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'kg'")).firstMatch.exists)
    }
}
