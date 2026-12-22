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

    /// Fentes alternées en 3/7 (Bas A, étape 3) : gauche, droite, série suivante, menu « Fin », abandon
    func testCoachFentes() {
        continueAfterFailure = true
        lancer(["-auto37"])
        let basA = app.buttons["Bas A"].firstMatch
        XCTAssertTrue(basA.waitForExistence(timeout: 8))
        jusqua(basA, 3)
        basA.tap(); sleep(1)
        let coach = app.buttons["coach-2"]
        jusqua(coach, 12)
        shot("c-00-etape")
        coach.tap()
        let passer = app.buttons["etalonnage-passer"]
        if passer.waitForExistence(timeout: 8) { passer.tap() }
        let decompte = app.descendants(matching: .any)["decompte-depart"].firstMatch
        for i in 1...4 {
            if decompte.waitForExistence(timeout: 4) { decompte.tap() }
            let fin = app.buttons["serie-finie"]
            _ = fin.waitForExistence(timeout: 5)
            shot("c-0\(i)-fentes")
            if i < 4 { fin.tap() }
        }
        app.buttons["terminer-coach"].tap(); sleep(1)
        shot("c-05-menu-fin")
        app.buttons["Abandonner sans enregistrer"].firstMatch.tap(); sleep(1)
        shot("c-06-abandon")
    }

    /// Repos de 15 s entre deux séries d'un 3/7
    func testCoachRepos() {
        continueAfterFailure = true
        lancer(["-auto37", "-tempo-test"])
        let coach = app.buttons["coach-1"]
        XCTAssertTrue(coach.waitForExistence(timeout: 8))
        jusqua(coach, 10)
        coach.tap()
        let decompte = app.descendants(matching: .any)["decompte-depart"].firstMatch
        if decompte.waitForExistence(timeout: 6) { decompte.tap() }
        let fin = app.buttons["serie-finie"]
        _ = fin.waitForExistence(timeout: 5)
        shot("r-01-serie")
        fin.tap()
        _ = app.buttons["passer"].waitForExistence(timeout: 5)
        shot("r-02-repos")
    }

    /// Aujourd'hui : étapes faites avant l'enregistrement, puis après, puis séance effacée
    func testAujourdhui() {
        continueAfterFailure = true
        lancer([])
        XCTAssertTrue(app.buttons["demarrer"].waitForExistence(timeout: 8))
        shot("t-01-vierge")
        for _ in 0..<2 {
            let rond = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'resultat-' AND NOT (value CONTAINS 'fait')")).firstMatch
            jusqua(rond)
            rond.tap()
            let ok = app.buttons["enregistrer-resultat"]
            if ok.waitForExistence(timeout: 5) { ok.tap(); sleep(1) }
        }
        shot("t-02-faites")
        for _ in 0..<4 { app.swipeDown() }
        sleep(1)
        shot("t-03-haut-en-cours")
        let fin = app.buttons["terminer"]
        jusqua(fin, 18)
        fin.tap(); sleep(2)
        app.buttons["Terminé"].firstMatch.tap(); sleep(2)
        for _ in 0..<8 { app.swipeDown() }
        sleep(1)
        shot("t-04-haut-enregistree")
        app.swipeUp(velocity: .slow); sleep(1)
        shot("t-05-programme-apres")
        app.swipeUp(velocity: .slow); sleep(1)
        shot("t-06-programme-apres")
    }
}
