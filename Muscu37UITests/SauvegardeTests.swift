import XCTest

/// 2.10 : sauvegarde automatique (dossier et restauration) et récap du dimanche dans les réglages
final class SauvegardeTests: XCTestCase {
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

    private func scrollTo(_ e: XCUIElement, max: Int = 10) {
        var n = 0
        while !e.isHittable && n < max { app.swipeUp(); n += 1 }
    }

    func testSauvegardeEtRecap() {
        let profil = app.buttons["Profil"]
        XCTAssertTrue(profil.waitForExistence(timeout: 8))
        profil.tap()

        // Profil : section « Sauvegarde automatique », puis la liste des copies (vide en test)
        // Liste paresseuse : la section n'existe qu'une fois affichée
        let restaurer = app.buttons["sauvegarde-restaurer"]
        _ = app.buttons["reglages"].waitForExistence(timeout: 5)
        var k = 0
        while !(restaurer.exists && restaurer.isHittable) && k < 12 { app.swipeUp(); k += 1 }
        XCTAssertTrue(restaurer.exists)
        XCTAssertTrue(app.buttons["sauvegarde-dossier"].exists)
        shot("sauvegarde-01-profil")
        // Le sélecteur de dossier s'ouvre bien (il ne s'ouvrait pas en 2.10.0)
        app.buttons["sauvegarde-dossier"].tap()
        let annuler = app.buttons.matching(NSPredicate(format: "label IN {'Annuler', 'Cancel', 'Fermer', 'Close'}")).firstMatch  // « Fermer » (croix) quand le sélecteur s'ouvre sur « Récents »
        XCTAssertTrue(annuler.waitForExistence(timeout: 20), "Le sélecteur de dossier s'ouvre")  // le sélecteur du système met parfois plus de 8 s à venir sur le simulateur
        shot("sauvegarde-01b-selecteur")
        annuler.tap()
        XCTAssertTrue(restaurer.waitForExistence(timeout: 5))
        restaurer.tap()
        XCTAssertTrue(app.staticTexts["Choisis d'abord le dossier des copies."].waitForExistence(timeout: 5))
        shot("sauvegarde-02-restaurer")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Réglages › Motivation : interrupteur du récap, actif par défaut
        var n = 0
        while !app.buttons["reglages"].isHittable && n < 10 { app.swipeDown(); n += 1 }
        app.buttons["reglages"].tap()
        let motivation = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Motivation'")).firstMatch
        XCTAssertTrue(motivation.waitForExistence(timeout: 5))
        scrollTo(motivation)
        motivation.tap()
        let recap = app.switches["Récap du dimanche soir"]
        XCTAssertTrue(recap.waitForExistence(timeout: 5))
        scrollTo(recap)
        XCTAssertEqual(recap.value as? String, "1")
        shot("sauvegarde-03-recap")
    }
}
