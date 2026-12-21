import XCTest

/// Captures de référence pour les maquettes (branche temporaire, jamais fusionnée)
final class CapturesMaquettesTests: XCTestCase {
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

    func testCaptures() {
        XCTAssertTrue(app.buttons["Profil"].waitForExistence(timeout: 8))
        let modifier = app.buttons["Modifier"].firstMatch
        var n = 0
        while !(modifier.exists && modifier.isHittable) && n < 6 { app.swipeUp(); n += 1 }
        modifier.tap()
        XCTAssertTrue(app.navigationBars.buttons["Annuler"].waitForExistence(timeout: 5))
        sleep(1)
        shot("e-01-editeur")
        app.swipeUp()
        sleep(1)
        shot("e-02-editeur-bas")
        let etape = app.buttons["ajouter-etape"]
        n = 0
        while !(etape.exists && etape.isHittable) && n < 15 { app.swipeUp(); n += 1 }
        etape.tap()
        sleep(1)
        shot("e-03-bibliotheque")
        let tuile = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Leg extension'")).firstMatch
        n = 0
        while !(tuile.exists && tuile.isHittable) && n < 10 { app.swipeUp(); n += 1 }
        tuile.tap()
        sleep(1)
        shot("e-04-dialogue")
    }
}
