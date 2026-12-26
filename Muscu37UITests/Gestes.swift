import XCTest

/// Gestes communs du robot : 6 des 11 échecs de la 2.14 venaient d'un toucher à côté, d'une saisie sans clavier ou d'une attente trop courte
class RobotTestCase: XCTestCase {
    var app: XCUIApplication!

    func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// Fait défiler jusqu'à ce que l'élément se touche, puis le remonte s'il est à moitié sous la barre d'onglets ou la mini-barre du coach, ou caché par l'en-tête
    func scrollTo(_ cible: XCUIElement, max: Int = 14) {
        let e = cible.firstMatch
        var n = 0
        while !(e.exists && e.isHittable) && n < max { app.swipeUp(); n += 1 }
        guard e.exists else { return }
        let bas = [app.buttons["mini-coach"].firstMatch, app.tabBars.firstMatch].filter { $0.exists && $0.isHittable }.map(\.frame.minY).min() ?? app.frame.maxY - 20
        // Défilé trop loin : le champ est passé sous l'en-tête figé
        if n > 0, e.frame.minY < 210 { glisser(210 - e.frame.minY + 40); return }
        let trop = e.frame.maxY + 12 - bas
        // Un élément plus haut que la moitié de l'écran se touche déjà : le remonter le ferait sortir par le haut
        guard trop > 0, e.frame.height < app.frame.height / 2 else { return }
        glisser(-min(trop + 12, app.frame.height * 0.35))
    }
    /// Page de l'étape `i` (0 pour la première), ouverte depuis la liste de l'accueil
    func ouvrirEtape(_ i: Int, file: StaticString = #filePath, line: UInt = #line) {
        let e = app.buttons["etape-\(i)"]
        XCTAssertTrue(e.waitForExistence(timeout: 8), "Étape \(i + 1) absente de la liste", file: file, line: line)
        scrollTo(e, max: 6)
        // Le numéro, à gauche : les noms d'exercices ouvrent leurs muscles
        e.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["fermer-etape"].waitForExistence(timeout: 8), "La page de l'étape s'ouvre", file: file, line: line)
    }
    func fermerEtape() {
        app.buttons["fermer-etape"].tap()
        XCTAssertTrue(app.buttons["fermer-etape"].waitForNonExistence(timeout: 5))
    }
    /// « Lancer le coach » dans la page de l'étape
    func lancerEtape(_ i: Int, file: StaticString = #filePath, line: UInt = #line) {
        ouvrirEtape(i, file: file, line: line)
        app.buttons["coach-\(i)"].tap()
    }
    /// Déplace la page de `dy` points, sans élan
    private func glisser(_ dy: CGFloat) {
        let depart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
        depart.press(forDuration: 0.05, thenDragTo: depart.withOffset(CGVector(dx: 0, dy: dy)), withVelocity: .slow, thenHoldForDuration: 0.1)
    }

    /// Touche le champ, attend le clavier, remplace le contenu et relit la valeur
    func ecrire(_ texte: String, dans champ: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        champ.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 8), "Clavier absent", file: file, line: line)
        // Double toucher : le nombre déjà là est sélectionné, la saisie le remplace
        if let v = champ.value as? String, !v.isEmpty, v != champ.placeholderValue { champ.doubleTap() }
        champ.typeText(texte)
        XCTAssertEqual(champ.value as? String, texte, "Saisie incomplète", file: file, line: line)
    }
}
