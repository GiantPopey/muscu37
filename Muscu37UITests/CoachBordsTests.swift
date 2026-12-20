import XCTest

/// Coach : toucher le bord droit avance d'une page, le bord gauche recule.
/// Batterie de touchers réalistes : partout le long des bandes, avec un doigt qui bouge un peu,
/// touchers rapides, appui long, pendant un repos ou une pause, et glissements qui commencent sur un bord.
final class CoachBordsTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        let demarrer = app.buttons["demarrer"]
        XCTAssertTrue(demarrer.waitForExistence(timeout: 8))
        demarrer.tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 6))
        XCTAssertEqual(page(), 0, "Le coach démarre sur la 1re page")
    }

    private var suivant: XCUIElement { app.buttons["bord-suivant"] }
    private var precedent: XCUIElement { app.buttons["bord-precedent"] }

    /// Numéro de la page affichée (publié par les bords pour les tests)
    private func page() -> Int { Int(suivant.value as? String ?? "") ?? -1 }

    /// Attend que la page affichée soit `n`
    private func attendre(_ n: Int, _ quoi: String, file: StaticString = #filePath, line: UInt = #line) {
        let ok = NSPredicate { _, _ in self.page() == n }
        let r = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: ok, object: nil)], timeout: 3)
        XCTAssertEqual(r, .completed, "\(quoi) : page \(page()) au lieu de \(n)", file: file, line: line)
    }

    /// Point dans une bande : x de 0 (bord de l'écran) à 1 (côté contenu), y de 0 (haut) à 1 (bas)
    private func point(_ bande: XCUIElement, x: CGFloat, y: CGFloat) -> XCUICoordinate {
        let bordEcran: CGFloat = bande == suivant ? 1 - x : x
        return bande.coordinate(withNormalizedOffset: CGVector(dx: bordEcran, dy: y))
    }

    func testBordDroitAvanceBordGaucheRecule() {
        point(suivant, x: 0.5, y: 0.5).tap()
        attendre(1, "Toucher le bord droit")
        point(precedent, x: 0.5, y: 0.5).tap()
        attendre(0, "Toucher le bord gauche")
    }

    /// Haut, milieu, bas de la bande ; tout contre le bord de l'écran ou côté contenu
    /// (l'étape Force du début compte 15 pages : 10 touchers à droite, puis 6 à gauche)
    func testToutLeLongDesBandes() {
        var n = 0
        for y in [0.03, 0.2, 0.5, 0.8, 0.97] as [CGFloat] {
            for x in [0.05, 0.95] as [CGFloat] {
                point(suivant, x: x, y: y).tap()
                n += 1
                attendre(n, "Bord droit à x=\(x) y=\(y)")
            }
        }
        for y in [0.03, 0.5, 0.97] as [CGFloat] {
            for x in [0.05, 0.95] as [CGFloat] {
                point(precedent, x: x, y: y).tap()
                n -= 1
                attendre(n, "Bord gauche à x=\(x) y=\(y)")
            }
        }
    }

    /// Un doigt qui glisse de quelques points (salle, mains moites) reste un toucher
    func testToucherQuiBougeUnPeu() {
        var n = 0
        for d in [CGVector(dx: 6, dy: 0), CGVector(dx: -6, dy: 4), CGVector(dx: 0, dy: 10), CGVector(dx: 8, dy: -8), CGVector(dx: -12, dy: 0)] {
            let p = point(suivant, x: 0.5, y: 0.5)
            p.press(forDuration: 0.05, thenDragTo: p.withOffset(d))
            n += 1
            attendre(n, "Toucher avec un mouvement de \(d)")
        }
        let p = point(precedent, x: 0.5, y: 0.4)
        p.press(forDuration: 0.05, thenDragTo: p.withOffset(CGVector(dx: 8, dy: 6)))
        attendre(n - 1, "Toucher gauche avec un léger mouvement")
    }

    /// Deux touchers rapprochés (pendant que la page tourne) comptent tous les deux
    func testTouchersRapides() {
        point(suivant, x: 0.5, y: 0.5).doubleTap()
        attendre(2, "Double toucher à droite")
        point(precedent, x: 0.5, y: 0.5).doubleTap()
        attendre(0, "Double toucher à gauche")
        point(suivant, x: 0.5, y: 0.3).tap()
        point(suivant, x: 0.5, y: 0.7).tap()
        point(suivant, x: 0.5, y: 0.5).tap()
        attendre(3, "Trois touchers à la suite")
    }

    /// Touchers rapides alternés droite / gauche (signalé le 20/12) : aucun n'est perdu, même celui sur la 1re page
    func testTouchersAlternesRapides() {
        let suite: [Bool] = [false, true, false, true, true, false, true]  // gauche sur la 1re page : sauté ; puis +1 −1 +1 +1 −1 +1
        for f in suite { point(f ? suivant : precedent, x: 0.5, y: 0.5).tap() }
        attendre(2, "Droite, gauche, droite… très vite")
        for f in [false, true, false, false] { point(f ? suivant : precedent, x: 0.5, y: 0.5).tap() }
        attendre(0, "Gauche, droite, gauche, gauche")
    }

    /// Longue série de touchers rapides, puis un toucher à deux doigts (geste interrompu) : les bords répondent toujours
    func testLongueSerieRapidePuisDeuxDoigts() {
        // Étape 2 (superset 3/7) : 23 pages
        let coach2 = app.buttons["coach-1"]
        app.buttons["fermer-coach"].tap()
        XCTAssertTrue(coach2.waitForExistence(timeout: 5))
        var n = 0
        while !coach2.isHittable && n < 6 { app.swipeUp(); n += 1 }
        coach2.tap()
        XCTAssertTrue(app.buttons["bord-suivant"].waitForExistence(timeout: 5))
        let p0 = page()
        for _ in 0..<12 { point(suivant, x: 0.05, y: 0.5).tap() }
        attendre(p0 + 12, "12 touchers rapides tout contre le bord")
        suivant.twoFingerTap()
        sleep(1)
        let p1 = page()
        point(suivant, x: 0.05, y: 0.5).tap()
        attendre(p1 + 1, "Toucher après un toucher à deux doigts")
        point(precedent, x: 0.05, y: 0.5).tap()
        attendre(p1, "Bord gauche après un toucher à deux doigts")
    }

    func testAppuiLong() {
        point(suivant, x: 0.5, y: 0.5).press(forDuration: 0.8)
        attendre(1, "Appui long à droite")
    }

    /// Première page : le bord gauche ne fait rien et ne bloque pas le bord droit ensuite
    func testRienAvantLaPremierePage() {
        point(precedent, x: 0.5, y: 0.5).tap()
        point(precedent, x: 0.5, y: 0.5).doubleTap()
        attendre(0, "Reculer depuis la 1re page")
        point(suivant, x: 0.5, y: 0.5).tap()
        attendre(1, "Le bord droit marche encore après")
    }

    /// Pendant un repos, en pause ou non, les bords tournent la page
    func testPendantLeReposEtEnPause() {
        app.buttons["fait"].tap()
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 5))
        let n = page()
        point(precedent, x: 0.5, y: 0.5).tap()
        attendre(n - 1, "Reculer depuis un repos")
        point(suivant, x: 0.5, y: 0.5).tap()
        attendre(n, "Revenir au repos")
        app.buttons["pause"].tap()
        point(suivant, x: 0.5, y: 0.5).tap()
        attendre(n + 1, "Avancer depuis un repos en pause")
    }

    /// Un glissement qui commence sur un bord tourne la page ; trop court, la page revient
    func testGlisserDepuisUnBord() {
        let d = point(suivant, x: 0.5, y: 0.5)
        d.press(forDuration: 0.05, thenDragTo: d.withOffset(CGVector(dx: -250, dy: 0)))
        attendre(1, "Glisser vers la gauche depuis le bord droit")
        let g = point(precedent, x: 0.5, y: 0.5)
        g.press(forDuration: 0.05, thenDragTo: g.withOffset(CGVector(dx: 250, dy: 0)))
        attendre(0, "Glisser vers la droite depuis le bord gauche")
        let c = point(suivant, x: 0.5, y: 0.5)
        c.press(forDuration: 0.3, thenDragTo: c.withOffset(CGVector(dx: -40, dy: 0)))
        attendre(0, "Glissement trop court : la page revient")
        point(suivant, x: 0.5, y: 0.5).tap()
        attendre(1, "Le toucher marche après un glissement annulé")
    }

    /// Glisser vers le bas depuis un bord réduit le coach, comme ailleurs sur la page
    func testGlisserVersLeBasDepuisUnBord() {
        let p = point(suivant, x: 0.5, y: 0.2)
        // 220 pt suffisent (seuil 140) : avant la 2.10.2, la page qui suit le doigt divisait le glissement par deux et l'échec était aléatoire
        p.press(forDuration: 0.05, thenDragTo: p.withOffset(CGVector(dx: 0, dy: 220)))
        XCTAssertTrue(app.buttons["mini-coach"].waitForExistence(timeout: 5), "Le coach est réduit")
        // Toucher la barre réduite rouvre le coach sur la même page
        app.buttons["mini-coach"].tap()
        XCTAssertTrue(suivant.waitForExistence(timeout: 5), "Le coach se rouvre")
        attendre(0, "Même page après réouverture")
    }

    /// Le bouton « Fait » au milieu reste indépendant des bords
    func testLeBoutonFaitResteIndependant() {
        app.buttons["fait"].tap()
        XCTAssertTrue(app.buttons["passer"].waitForExistence(timeout: 5))
        let n = page()
        app.buttons["passer"].tap()
        attendre(n + 1, "« Passer le repos »")
        point(suivant, x: 0.5, y: 0.5).tap()
        attendre(n + 2, "Bord droit après « Passer »")
    }
}
