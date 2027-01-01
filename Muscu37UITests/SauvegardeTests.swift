import XCTest

/// 2.10 : sauvegarde automatique (dossier et restauration) et récap du dimanche dans les réglages
final class SauvegardeTests: RobotTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
    }

    func testSauvegardeEtRecap() {
        // Profil › Mes données › Sauvegarde automatique : le dossier, puis la liste des copies (vide en test)
        ouvrirProfil("reglages-donnees")
        let restaurer = app.buttons["sauvegarde-restaurer"], auto = app.buttons["sauvegarde-auto"]
        XCTAssertTrue(restaurer.waitForExistence(timeout: 8))
        auto.tap()
        XCTAssertTrue(app.buttons["sauvegarde-dossier"].waitForExistence(timeout: 8))
        shot("sauvegarde-01-dossier")
        // Le sélecteur de dossier s'ouvre bien (il ne s'ouvrait pas en 2.10.0)
        app.buttons["sauvegarde-dossier"].tap()
        let annuler = app.buttons.matching(NSPredicate(format: "label IN {'Annuler', 'Cancel', 'Fermer', 'Close'}")).firstMatch  // « Fermer » (croix) quand le sélecteur s'ouvre sur « Récents »
        XCTAssertTrue(annuler.waitForExistence(timeout: 20), "Le sélecteur de dossier s'ouvre")  // le sélecteur du système met parfois plus de 8 s à venir sur le simulateur
        shot("sauvegarde-01b-selecteur")
        annuler.tap()
        XCTAssertTrue(app.buttons["sauvegarde-dossier"].waitForExistence(timeout: 8))
        // Page poussée : glisser depuis le milieu revient d'une page, sans fermer le Profil
        glisserRetour()
        XCTAssertTrue(auto.waitForExistence(timeout: 8), "Glisser revient à Mes données")
        XCTAssertTrue(app.navigationBars["Mes données"].exists)
        restaurer.tap()
        XCTAssertTrue(app.staticTexts["Choisis d'abord le dossier des copies"].waitForExistence(timeout: 5))
        shot("sauvegarde-02-restaurer")
        retour()
        XCTAssertTrue(auto.waitForExistence(timeout: 8))
        glisserRetour()

        // Rappels › Motivation : interrupteur du récap, actif par défaut
        XCTAssertTrue(app.buttons["reglages-rappels"].waitForExistence(timeout: 5))
        app.buttons["reglages-rappels"].tap()
        let motivation = app.buttons["reglages-motivation"]
        XCTAssertTrue(motivation.waitForExistence(timeout: 5))
        scrollTo(motivation)
        motivation.tap()
        let recap = app.switches["recap-dimanche"]
        XCTAssertTrue(recap.waitForExistence(timeout: 5))
        scrollTo(recap)
        XCTAssertEqual(recap.value as? String, "1")
        shot("sauvegarde-03-recap")

        // Première page : le même geste ferme le Profil
        retour()
        XCTAssertTrue(motivation.waitForExistence(timeout: 8))
        retour()
        XCTAssertTrue(app.navigationBars["Profil"].waitForExistence(timeout: 8))
        sleep(1)
        glisserRetour()
        XCTAssertTrue(app.navigationBars["Profil"].waitForNonExistence(timeout: 8), "Glisser ferme le Profil")
        XCTAssertTrue(app.buttons["demarrer"].waitForExistence(timeout: 8))
    }
}
