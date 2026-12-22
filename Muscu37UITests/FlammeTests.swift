import XCTest

/// Feuille de la flamme dans ses trois états (allumée, en danger, glacée) : badge touché, titre, échéance, frise et règles vérifiés
final class FlammeTests: XCTestCase {
    private var app: XCUIApplication!

    private func lancer(_ cas: String) {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uitest", cas, "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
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
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'séance sur 7 jours' OR label CONTAINS 'séances sur 7 jours'")).firstMatch.exists)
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
        XCTAssertTrue(app.staticTexts["Comment ça marche"].exists)
        app.buttons["OK"].tap()
        sleep(1)
        XCTAssertFalse(app.staticTexts["serie-titre"].exists, "la feuille se ferme")
    }

    /// Une seule séance (avant-hier) : pas encore de flamme, mais la date limite de la suivante ; glaçon en bleu
    func testFlammeAvecUneSeance() {
        lancer("-flamme-une")
        let badge = app.buttons["serie"].firstMatch
        XCTAssertTrue(badge.waitForExistence(timeout: 10))
        badge.tap()
        let d = app.staticTexts["serie-detail"]
        XCTAssertTrue(d.waitForExistence(timeout: 5))
        XCTAssertTrue(d.label.contains("Encore une séance d'ici"), "détail : \(d.label)")
        XCTAssertTrue(app.staticTexts["serie-titre"].label.contains("Pas encore de flamme"))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Flamme · 1 séance sur 7 jours'")).firstMatch.exists)
        shot("flamme-une-01")
    }

    func testFlammeEnDanger() {
        lancer("-flamme-danger")
        ouvrir("en danger", "danger")
        XCTAssertTrue(app.staticTexts["serie-echeance"].label.contains("Dernier délai"))
    }

    func testFlammeGlacee() {
        lancer("-flamme-glacee")
        ouvrir("glacée", "glacee", jours: 28)
        XCTAssertTrue(app.staticTexts["serie-echeance"].label.contains("ta flamme s'éteint"))
    }
}
