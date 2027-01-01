import XCTest

/// Mesure temporaire : quels glissements de retour aboutissent, page par page
final class EssaiRetourTests: RobotTestCase {
    func testMesure() {
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        var bilan: [String] = []
        func geste(_ v: XCUIGestureVelocity, _ tenu: Double) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.6))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.6)), withVelocity: v, thenHoldForDuration: tenu)
        }
        let modes: [(String, () -> Void)] = [("rapide", { geste(.fast, 0) }), ("tenu", { geste(.fast, 0.4) }), ("lent", { geste(.default, 0) }), ("swipeRight", { self.app.swipeRight(velocity: .fast) })]
        func mesure(_ page: String, _ ouvrir: XCUIElement) {
            for (nom, g) in modes {
                var ok = 0
                for _ in 0..<3 {
                    guard ouvrir.waitForExistence(timeout: 8), ouvrir.isHittable else { bilan.append("\(page) \(nom) : bloqué"); return }
                    ouvrir.tap(); sleep(1)
                    g(); sleep(1)
                    if ouvrir.exists && ouvrir.isHittable { ok += 1 } else { retour(); sleep(1) }
                }
                bilan.append("\(page) \(nom) \(ok)/3")
            }
        }
        app.tabBars.buttons.element(boundBy: 1).tap(); sleep(1)
        mesure("témoin disques", app.buttons["disques"])
        app.tabBars.buttons.element(boundBy: 0).tap()
        ouvrirProfil()
        mesure("aide", app.buttons["reglages-aide"])
        mesure("pendant", app.buttons["reglages-pendant"])
        mesure("donnees", app.buttons["reglages-donnees"])
        app.buttons["reglages-donnees"].tap()
        mesure("auto", app.buttons["sauvegarde-auto"])
        XCTFail("MESURE " + bilan.joined(separator: " | "))
    }
}
