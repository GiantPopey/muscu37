import XCTest

/// Captures de référence pour les maquettes (branche temporaire, jamais fusionnée)
final class CapturesMaquettesTests: XCTestCase {
    private var app: XCUIApplication!

    private func lancer(_ extra: [String]) {
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"] + extra
        app.launch()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func jusqua(_ e: XCUIElement, _ max: Int = 10) {
        var n = 0
        while !(e.exists && e.isHittable) && n < max { app.swipeUp(); n += 1 }
    }

    func testFlammeAllumee() {
        continueAfterFailure = true
        lancer(["-rangs-debloques"])
        let flamme = app.buttons["serie"].firstMatch
        XCTAssertTrue(flamme.waitForExistence(timeout: 8))
        flamme.tap(); sleep(1)
        shot("f-01-flamme-allumee")
        app.swipeUp(); sleep(1)
        shot("f-02-flamme-bas")
        app.buttons["OK"].firstMatch.tap(); sleep(1)
        app.buttons["Profil"].tap(); sleep(1)
        shot("f-03-profil-xp")
        app.buttons["Terminé"].firstMatch.tap(); sleep(1)
        app.tabBars.buttons["Rangs"].tap(); sleep(1)
        shot("f-04-rangs")
    }

    func testFlammeEteinteEtFin() {
        continueAfterFailure = true
        lancer([])
        let flamme = app.buttons["serie"].firstMatch
        XCTAssertTrue(flamme.waitForExistence(timeout: 8))
        flamme.tap(); sleep(1)
        shot("f-05-flamme-eteinte")
        app.buttons["OK"].firstMatch.tap(); sleep(1)
        for _ in 0..<2 {
            let rond = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'resultat-'")).firstMatch
            jusqua(rond)
            rond.tap()
            let ok = app.buttons["enregistrer-resultat"]
            XCTAssertTrue(ok.waitForExistence(timeout: 5))
            ok.tap(); sleep(1)
        }
        let fin = app.buttons["terminer"]
        jusqua(fin, 15)
        fin.tap(); sleep(2)
        shot("f-06-fin-seance")
        app.swipeUp(); sleep(1)
        shot("f-07-fin-seance-bas")
    }
}
