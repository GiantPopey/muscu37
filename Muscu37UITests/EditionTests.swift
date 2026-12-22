import XCTest

/// Retirer / ajouter un exercice (aujourd'hui seulement ou dans le programme) et tempo d'un exercice : chaque bouton touché, son effet vérifié
final class EditionTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-tempo-test", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func scrollTo(_ e: XCUIElement, max: Int = 10) {
        var n = 0
        while !(e.exists && e.isHittable) && n < max { app.swipeUp(); n += 1 }
    }

    /// Glisser la rangée vers la gauche depuis le nom de l'exercice (à droite du rond « résultat »)
    private func ouvrirLigne(_ x: String) {
        let rond = app.buttons["resultat-\(x)"]
        XCTAssertTrue(rond.waitForExistence(timeout: 8))
        scrollTo(rond)
        let depart = rond.coordinate(withNormalizedOffset: CGVector(dx: 4, dy: 0.5))
        depart.press(forDuration: 0.05, thenDragTo: depart.withOffset(CGVector(dx: -220, dy: 0)))
    }

    /// Au programme : glisser, « Retirer », aujourd'hui seulement ; la pastille « Modifiée aujourd'hui » remet l'étape
    func testRetirerAujourdhuiPuisRemettre() {
        ouvrirLigne("poulPecs")
        let retirer = app.buttons["glisser-retirer"].firstMatch
        XCTAssertTrue(retirer.waitForExistence(timeout: 5), "Le glissement montre « Retirer »")
        XCTAssertTrue(app.buttons["glisser-tempo"].firstMatch.exists, "Exercice 3/7 mesuré : « Tempo » aussi")
        shot("edition-01-glisse")
        retirer.tap()
        let aujourdhui = app.buttons["Pour la séance d'aujourd'hui seulement"].firstMatch
        XCTAssertTrue(aujourdhui.waitForExistence(timeout: 5))
        shot("edition-02-question")
        aujourdhui.tap()
        let pastille = app.buttons["modifiee-1"]
        XCTAssertTrue(pastille.waitForExistence(timeout: 5), "L'étape porte « Modifiée aujourd'hui »")
        XCTAssertFalse(app.buttons["resultat-poulPecs"].exists, "L'écarté n'est plus dans la séance")
        shot("edition-03-sans-ecarte")
        pastille.tap()
        let remettre = app.alerts.buttons["Remettre"]
        XCTAssertTrue(remettre.waitForExistence(timeout: 5))
        remettre.tap()
        XCTAssertTrue(app.buttons["resultat-poulPecs"].waitForExistence(timeout: 5), "L'écarté revient")
        XCTAssertFalse(pastille.exists)
    }

    /// Modifier : « − » pose la question ; aujourd'hui seulement = barré + ↺ ; dans le programme = parti ; ajout d'un 2e exercice = même question
    func testEditeurRetirerAjouter() {
        let modifier = app.buttons["Modifier"].firstMatch
        scrollTo(modifier, max: 6)
        modifier.tap()
        let moins = app.buttons["retirer-poulPecs"]
        XCTAssertTrue(moins.waitForExistence(timeout: 5))
        moins.tap()
        let aujourdhui = app.buttons["Pour la séance d'aujourd'hui seulement"].firstMatch
        XCTAssertTrue(aujourdhui.waitForExistence(timeout: 5), "Le « − » pose la question")
        aujourdhui.tap()
        let remettre = app.buttons["remettre-poulPecs"]
        XCTAssertTrue(remettre.waitForExistence(timeout: 5), "Retiré aujourd'hui : barré, avec ↺")
        shot("edition-04-editeur-barre")
        remettre.tap()
        XCTAssertTrue(moins.waitForExistence(timeout: 5), "↺ remet l'exercice")
        XCTAssertFalse(remettre.exists)
        moins.tap()
        app.buttons["Dans le programme"].firstMatch.tap()
        XCTAssertFalse(moins.waitForExistence(timeout: 2), "Dans le programme : l'exercice est parti")
        let ajouter = app.buttons.matching(NSPredicate(format: "label CONTAINS '2e exercice'")).firstMatch
        XCTAssertTrue(ajouter.waitForExistence(timeout: 5))
        ajouter.tap()
        let tuile = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Shrugs'")).firstMatch
        var n = 0
        while !(tuile.exists && tuile.isHittable) && n < 10 { app.swipeUp(); n += 1 }
        tuile.tap()
        let programme = app.buttons["Dans le programme"].firstMatch
        XCTAssertTrue(programme.waitForExistence(timeout: 5), "L'ajout d'un 2e exercice pose la même question")
        shot("edition-05-ajout-question")
        programme.tap()
        XCTAssertTrue(app.buttons["retirer-shrugs"].waitForExistence(timeout: 5), "Shrugs ajouté à l'étape")
        // Exercice ajouté pour aujourd'hui seulement : le « − » ne propose que « aujourd'hui seulement »
        app.buttons["retirer-shrugs"].tap()
        app.buttons["Dans le programme"].firstMatch.tap()
        XCTAssertFalse(app.buttons["retirer-shrugs"].waitForExistence(timeout: 2), "Shrugs retiré du programme")
        ajouter.tap()
        n = 0
        while !(tuile.exists && tuile.isHittable) && n < 10 { app.swipeUp(); n += 1 }
        tuile.tap()
        XCTAssertTrue(aujourdhui.waitForExistence(timeout: 5))
        aujourdhui.tap()
        XCTAssertTrue(app.buttons["retirer-shrugs"].waitForExistence(timeout: 5), "Shrugs ajouté pour aujourd'hui")
        app.buttons["retirer-shrugs"].tap()
        XCTAssertTrue(aujourdhui.waitForExistence(timeout: 5), "Le « − » pose la question")
        XCTAssertFalse(app.buttons["Dans le programme"].exists, "Pas de « Dans le programme » pour un exercice ajouté aujourd'hui")
        shot("edition-06-retrait-du-jour")
        aujourdhui.tap()
        XCTAssertFalse(app.buttons["retirer-shrugs"].waitForExistence(timeout: 2), "Shrugs retiré pour aujourd'hui")
        app.navigationBars.buttons["Annuler"].firstMatch.tap()
    }

    /// Tempo d'un exercice : par glissement (C), dans « Résultat » (B), et depuis Réinitialiser (A)
    func testTempoDUnExercice() {
        ouvrirLigne("poulPecs")
        let tempo = app.buttons["glisser-tempo"].firstMatch
        XCTAssertTrue(tempo.waitForExistence(timeout: 5))
        tempo.tap()
        XCTAssertTrue(app.alerts.buttons["Réinitialiser"].waitForExistence(timeout: 5))
        shot("edition-06-tempo-alerte")
        app.alerts.buttons["Réinitialiser"].tap()
        ouvrirLigne("poulPecs")
        XCTAssertTrue(app.buttons["glisser-retirer"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["glisser-tempo"].firstMatch.exists, "Tempo remis à zéro : plus de bouton « Tempo »")
        app.swipeDown()

        let rond = app.buttons["resultat-curlBarre"]
        scrollTo(rond)
        rond.tap()
        let lien = app.buttons["resultat-tempo"]
        XCTAssertTrue(lien.waitForExistence(timeout: 5), "« Résultat » montre le tempo appris")
        shot("edition-07-resultat-tempo")
        lien.tap()
        app.alerts.buttons["Réinitialiser"].tap()
        XCTAssertFalse(lien.waitForExistence(timeout: 2), "Remis à zéro : la ligne disparaît")
        app.buttons["Fermer"].firstMatch.tap()

        app.buttons["Profil"].tap()
        let reset = app.buttons["reinitialiser"]
        scrollTo(reset, max: 15)
        reset.tap()
        XCTAssertTrue(app.switches["donnees-reglages"].waitForExistence(timeout: 5), "Ligne « Réglages »")
        let ligne = app.buttons["tempo-exercice"]
        scrollTo(ligne)
        ligne.tap()
        let leg = app.buttons["tempo-legExt"]
        XCTAssertTrue(leg.waitForExistence(timeout: 5), "La liste montre les exercices mesurés")
        shot("edition-08-liste-tempo")
        leg.tap()
        app.alerts.buttons["Réinitialiser"].tap()
        XCTAssertFalse(leg.waitForExistence(timeout: 2), "L'exercice sort de la liste")
    }
}
