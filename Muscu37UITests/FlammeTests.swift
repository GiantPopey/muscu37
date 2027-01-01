import XCTest

/// Feuille de la flamme dans ses trois états (allumée, en danger, glacée) : badge touché, titre, échéance, frise et règles vérifiés
final class FlammeTests: RobotTestCase {
    private func lancer(_ cas: String) {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uitest", cas, "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
    }

    /// Ouvre la feuille par le badge et vérifie le titre, l'échéance et la frise
    private func ouvrir(_ titre: String, _ nom: String, jours: Int = 31) {
        let badge = app.buttons["serie"].firstMatch
        XCTAssertTrue(badge.waitForExistence(timeout: 10))
        XCTAssertTrue(badge.label.contains("\(jours) jour"), "badge : \(badge.label)")
        badge.tap()
        let t = app.staticTexts["serie-titre"]
        XCTAssertTrue(t.waitForExistence(timeout: 5))
        XCTAssertTrue(t.label.contains(titre), "titre : \(t.label)")
        XCTAssertTrue(app.staticTexts["serie-echeance"].exists, "échéance affichée")
        XCTAssertTrue(app.buttons["serie-acheter-glacon"].exists)
        shot("flamme-\(nom)-01")
        let frise = app.descendants(matching: .any)["serie-frise"]
        var n = 0
        while !(frise.exists && frise.isHittable) && n < 4 { app.swipeUp(); n += 1 }
        XCTAssertTrue(frise.exists, "frise des 28 jours")
        shot("flamme-\(nom)-02-frise")
    }

    func testFlammeAllumee() {
        lancer("-flamme-allumee")
        ouvrir("31 jours", "allumee")
        // Le règlement et le bonus de la semaine sont une page plus loin
        let regles = app.buttons["serie-regles"]
        XCTAssertTrue(regles.exists)
        regles.tap()
        XCTAssertTrue(app.descendants(matching: .any)["serie-bonus"].firstMatch.waitForExistence(timeout: 8), "bonus de la semaine et règles")
        shot("flamme-allumee-03-regles")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["serie-titre"].waitForExistence(timeout: 8))
        app.buttons["fermer"].tap()
        XCTAssertTrue(app.staticTexts["serie-titre"].waitForNonExistence(timeout: 5), "la croix ferme la feuille")
        // Glisser vers la droite, depuis le milieu : même effet ; un petit glissement ne ferme rien
        app.buttons["serie"].firstMatch.tap()
        let titre = app.staticTexts["serie-titre"]
        XCTAssertTrue(titre.waitForExistence(timeout: 5))
        glisser(de: 0.4, a: 0.5)
        sleep(1)
        XCTAssertTrue(titre.exists, "un petit glissement ne ferme pas")
        glisser(de: 0.3, a: 0.85)
        XCTAssertTrue(titre.waitForNonExistence(timeout: 5), "glisser vers la droite ferme la feuille")
    }

    private func glisser(de x: CGFloat, a x2: CGFloat) {
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: x2, dy: 0.5)), withVelocity: .slow, thenHoldForDuration: 0.1)
    }

    /// Une seule séance (avant-hier) : pas encore de flamme, mais la date limite de la suivante ; glaçon en bleu
    func testFlammeAvecUneSeance() {
        lancer("-flamme-une")
        let badge = app.buttons["serie"].firstMatch
        XCTAssertTrue(badge.waitForExistence(timeout: 10))
        badge.tap()
        let d = app.staticTexts["serie-echeance"]
        XCTAssertTrue(d.waitForExistence(timeout: 5))
        XCTAssertTrue(d.label.contains("Encore une d'ici"), "échéance : \(d.label)")
        XCTAssertTrue(app.staticTexts["serie-titre"].label.contains("Pas encore de flamme"))
        shot("flamme-une-01")
    }

    func testFlammeEnDanger() {
        lancer("-flamme-danger")
        ouvrir("en danger", "danger")
        XCTAssertTrue(app.staticTexts["serie-echeance"].label.contains("23 h 59"))
    }

    func testFlammeGlacee() {
        lancer("-flamme-glacee")
        ouvrir("glacée", "glacee", jours: 28)
        XCTAssertTrue(app.staticTexts["serie-echeance"].label.contains("Une séance la rallume"))
    }
}
