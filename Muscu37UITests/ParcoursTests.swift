import XCTest

final class ParcoursTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func scrollTo(_ e: XCUIElement, max: Int = 14) {
        var n = 0
        while !e.isHittable && n < max { app.swipeUp(); n += 1 }
    }

    private func byId(_ prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).firstMatch
    }

    func testParcoursComplet() {
        // 1. Écran Aujourd'hui (après l'écran d'ouverture)
        let demarrer = app.buttons["demarrer"]
        XCTAssertTrue(demarrer.waitForExistence(timeout: 8))
        shot("01-aujourdhui")

        // 2. Coach : série, repos, pause, +15 s, passer, fermer
        demarrer.tap()
        let fait = app.buttons["fait"]
        XCTAssertTrue(fait.waitForExistence(timeout: 6))
        shot("02-coach-serie")
        fait.tap()
        let pause = app.buttons["pause"]
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        sleep(1)
        shot("03-coach-repos")
        pause.tap()
        sleep(1)
        shot("04-coach-pause")
        if app.buttons["+15 s"].exists { app.buttons["+15 s"].tap() }
        app.buttons["passer"].tap()
        XCTAssertTrue(fait.waitForExistence(timeout: 5))
        // La flèche réduit le coach : la séance continue dans la mini-barre
        app.buttons["fermer-coach"].tap()
        XCTAssertTrue(app.buttons["mini-coach"].waitForExistence(timeout: 6))
        shot("04b-mini-coach")
        XCTAssertTrue(demarrer.waitForExistence(timeout: 6))

        // 3. Résultat d'un exercice : en partie, avec ressenti
        let rond = byId("resultat-")
        scrollTo(rond, max: 4)
        XCTAssertTrue(rond.waitForExistence(timeout: 5))
        rond.tap()
        let partiel = app.buttons["option-part"]
        XCTAssertTrue(partiel.waitForExistence(timeout: 5))
        partiel.tap()
        let ressenti = app.buttons["ressenti-2"]
        scrollTo(ressenti, max: 4)
        if ressenti.exists { ressenti.tap() }
        shot("05-resultat")
        app.buttons["enregistrer-resultat"].tap()

        // 4. Profil et son du minuteur
        app.swipeDown(); app.swipeDown()
        let profil = app.buttons["Profil"]
        XCTAssertTrue(profil.waitForExistence(timeout: 5))
        profil.tap()
        let son = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Son du minuteur'")).firstMatch
        XCTAssertTrue(son.waitForExistence(timeout: 5))
        shot("06-profil")
        son.tap()
        XCTAssertTrue(app.switches["Son"].waitForExistence(timeout: 5))
        shot("07-son")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Terminé"].tap()

        // 5. Enregistrer la séance
        let fin = app.buttons["terminer"]
        scrollTo(fin)
        fin.tap()
        XCTAssertTrue(app.staticTexts["seance-enregistree"].waitForExistence(timeout: 6))
        shot("08-seance-enregistree")
        app.buttons["Terminé"].tap()
        if app.buttons["Continuer"].waitForExistence(timeout: 3) { app.buttons["Continuer"].tap() }

        // 6. Rangs
        app.tabBars.buttons["Rangs"].tap()
        XCTAssertTrue(app.staticTexts["Niveau 1"].waitForExistence(timeout: 5))
        shot("09-rangs")

        // 7. Progrès : calendrier et pesée
        app.tabBars.buttons["Progrès"].tap()
        XCTAssertTrue(app.buttons["Mois"].waitForExistence(timeout: 5))
        shot("10-calendrier")
        let poids = app.textFields["Poids en kg"]
        scrollTo(poids)
        poids.tap()
        poids.typeText("95.4")
        app.buttons["Ajouter"].tap()
        shot("11-progres")
    }
}
