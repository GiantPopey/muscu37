import XCTest

/// 2.16 : plein écran (glisser, changer d'étape sans rien perdre), et retour à la liste
final class AccueilTests: RobotTestCase {
    func testPleinEcranChangerDEtape() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        XCTAssertTrue(app.buttons["demarrer"].waitForExistence(timeout: 10))
        shot("accueil-01-liste")
        app.buttons["vue-plein"].tap()
        let premiere = app.buttons["plein-0"], deuxieme = app.buttons["plein-1"], troisieme = app.buttons["plein-2"]
        XCTAssertTrue(premiere.waitForExistence(timeout: 5))
        sleep(1)
        shot("accueil-02-plein")
        // Glisser à gauche puis à droite : un autre jour, rien ne démarre ; après Haut 1, il n'y a rien avant
        let titre = { (t: String) in self.app.buttons.matching(NSPredicate(format: "label == %@ AND selected == true", t)).firstMatch }
        app.swipeRight()
        XCTAssertTrue(titre("Haut 1").waitForExistence(timeout: 3), "Le glissement s'arrête au premier jour")
        // Deux glissements coup sur coup : deux jours plus loin, aucun n'est perdu
        let main = app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.35))
        for _ in 0..<2 { main.press(forDuration: 0.01, thenDragTo: main.withOffset(CGVector(dx: -160, dy: 0)), withVelocity: .fast, thenHoldForDuration: 0) }
        XCTAssertTrue(titre("Haut 2").waitForExistence(timeout: 3), "Deux glissements rapides : deux jours")
        for _ in 0..<2 { main.press(forDuration: 0.01, thenDragTo: main.withOffset(CGVector(dx: 160, dy: 0)), withVelocity: .fast, thenHoldForDuration: 0) }
        XCTAssertTrue(titre("Haut 1").waitForExistence(timeout: 3))
        // Glissement commencé sur « + » : le jour change, pas la charge
        let plus = app.buttons["charge-plus-devInc"], charge = app.buttons["charge-devInc"], avant = charge.value as? String
        let p = plus.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        p.press(forDuration: 0.05, thenDragTo: p.withOffset(CGVector(dx: -150, dy: 0)))
        XCTAssertTrue(titre("Bas 1").waitForExistence(timeout: 5))
        sleep(1)
        app.swipeRight()
        XCTAssertTrue(titre("Haut 1").waitForExistence(timeout: 5))
        sleep(1)
        XCTAssertEqual(charge.value as? String, avant, "La charge n'a pas bougé")
        // Charge écrite en plein écran : le clavier ne referme pas la question
        charge.tap()
        let case_ = app.alerts.textFields.firstMatch
        XCTAssertTrue(case_.waitForExistence(timeout: 5))
        case_.typeText("32,5")
        app.alerts.buttons["OK"].tap()
        sleep(1)
        XCTAssertEqual(charge.value as? String, "32,5 kg")
        app.swipeLeft()
        XCTAssertTrue(titre("Bas 1").waitForExistence(timeout: 5), "Glisser à gauche montre Bas 1")
        sleep(1)
        shot("accueil-02b-bas-a")
        XCTAssertFalse(app.buttons["fait"].exists)
        app.swipeRight()
        XCTAssertTrue(titre("Haut 1").waitForExistence(timeout: 5))
        sleep(1)
        // La semaine, avec sa question : aller, puis retour
        for n in 0..<2 {
            let avant = app.buttons["semaine"].label, apres = avant.hasSuffix("A") ? "B" : "A"
            app.buttons["semaine"].tap()
            let oui = app.alerts.buttons["Passer en semaine \(apres)"]
            XCTAssertTrue(oui.waitForExistence(timeout: 5))
            if n == 0 { shot("accueil-02c-semaine") }
            oui.tap()
            sleep(1)
            XCTAssertTrue(app.buttons["semaine"].label.hasSuffix("Semaine \(apres)"))
        }
        app.swipeUp()
        XCTAssertTrue(deuxieme.waitForExistence(timeout: 5))
        sleep(1)
        XCTAssertTrue(deuxieme.isHittable, "Une étape par écran")
        shot("accueil-03-etape2")
        deuxieme.tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 8))
        app.buttons["fait"].tap()
        XCTAssertTrue(app.buttons["passer"].waitForExistence(timeout: 5))
        app.buttons["fermer-coach"].tap()
        XCTAssertTrue(app.buttons["mini-coach"].waitForExistence(timeout: 6), "La barre du coach reste")
        sleep(1)
        shot("accueil-04-en-cours")
        app.swipeUp()
        XCTAssertTrue(troisieme.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["mini-coach"].exists, "Glisser ne fait que regarder")
        sleep(1)
        shot("accueil-05-etape3")
        troisieme.tap()
        let passer = app.alerts.buttons["Passer à l'étape 3"]
        XCTAssertTrue(passer.waitForExistence(timeout: 5))
        shot("accueil-06-question")
        passer.tap()
        // Tirage serré : la charge peut manquer, le coach s'ouvre sinon directement
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 8))
        app.buttons["fermer-coach"].tap()
        XCTAssertTrue(app.buttons["mini-coach"].waitForExistence(timeout: 6))
        app.swipeDown()
        XCTAssertTrue(deuxieme.waitForExistence(timeout: 5))
        sleep(1)
        XCTAssertEqual(deuxieme.label, "Reprendre à la série 2")
        shot("accueil-07-en-partie")
        app.buttons["vue-liste"].tap()
        XCTAssertTrue(app.buttons["etape-1"].waitForExistence(timeout: 5))
        sleep(1)
        shot("accueil-08-liste-en-partie")
        // La vue choisie est gardée
        app.buttons["vue-plein"].tap()
        app.terminate()
        app.launchArguments.append("-garde-vue")
        app.launch()
        XCTAssertTrue(app.buttons["vue-liste"].waitForExistence(timeout: 10))
        app.buttons["vue-liste"].tap()
    }
}
