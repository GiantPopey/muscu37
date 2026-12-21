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
        let coach = app.buttons["coach-1"]
        XCTAssertTrue(app.buttons["Profil"].waitForExistence(timeout: 8))
        var n = 0
        while !(coach.exists && coach.isHittable) && n < 10 { app.swipeUp(); n += 1 }
        shot("m-01-etape2")
        app.swipeDown()
        shot("m-02-etape2-haut")
        let dot = app.buttons["resultat-poulPecs"]
        n = 0
        while !(dot.exists && dot.isHittable) && n < 10 { app.swipeUp(); n += 1 }
        dot.tap()
        sleep(1)
        shot("m-03-resultat")
        app.swipeUp()
        shot("m-04-resultat-bas")
        app.buttons["Fermer"].firstMatch.tap()

        app.buttons["Profil"].tap()
        let reset = app.buttons["reinitialiser"]
        n = 0
        while !(reset.exists && reset.isHittable) && n < 15 { app.swipeUp(); n += 1 }
        shot("m-05-profil-donnees")
        reset.tap()
        sleep(1)
        shot("m-06-reinitialiser")
        app.buttons["Annuler"].firstMatch.tap()
        let exporter = app.buttons["Exporter mes données…"]
        n = 0
        while !(exporter.exists && exporter.isHittable) && n < 15 { app.swipeUp(); n += 1 }
        exporter.tap()
        sleep(1)
        shot("m-07-exporter")
        app.buttons["Terminé"].firstMatch.tap()
        sleep(1)
        let reglages = app.buttons["reglages"]
        n = 0
        while !(reglages.exists && reglages.isHittable) && n < 15 { app.swipeDown(); n += 1 }
        reglages.tap()
        sleep(1)
        shot("m-08-reglages")
    }
}
