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

    /// Fait défiler jusqu'à ce que l'élément se touche, puis le remonte s'il est à moitié sous la barre d'onglets.
    /// au-dessus : bouton fixe qui recouvre le bas de la page
    func scrollTo(_ e: XCUIElement, max: Int = 14, auDessus fixe: XCUIElement? = nil) {
        var n = 0
        while !(e.exists && e.isHittable) && n < max { app.swipeUp(); n += 1 }
        guard e.exists else { return }
        let barre = app.tabBars.firstMatch
        let bas = fixe.map(\.frame.minY) ?? (barre.exists && barre.isHittable ? barre.frame.minY : app.frame.maxY - 20)
        let trop = e.frame.maxY + 12 - bas
        // Un élément plus haut que la moitié de l'écran se touche déjà : le remonter le ferait sortir par le haut
        guard trop > 0, e.frame.height < app.frame.height / 2 else { return }
        let depart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
        depart.press(forDuration: 0.05, thenDragTo: depart.withOffset(CGVector(dx: 0, dy: -min(trop + 12, app.frame.height * 0.35))))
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
