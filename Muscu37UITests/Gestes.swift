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
        // Sous un bouton fixe en bas de page, le toucher irait à ce bouton
        let bas = [app.buttons["mini-coach"].firstMatch, app.buttons["enregistrer-programme"].firstMatch, app.buttons["Créer mon exercice"].firstMatch, app.buttons["onglet-rangs"].firstMatch].filter { $0.exists && $0.isHittable }.map(\.frame.minY).min() ?? app.frame.maxY - 20
        // Défilé trop loin : le champ est passé sous l'en-tête figé
        if n > 0, e.frame.minY < 210 { glisser(210 - e.frame.minY + 40); return }
        let trop = e.frame.maxY + 12 - bas
        // Un élément plus haut que la moitié de l'écran se touche déjà : le remonter le ferait sortir par le haut
        guard trop > 0, e.frame.height < app.frame.height / 2 else { return }
        glisser(-min(trop + 12, app.frame.height * 0.35))
    }
    /// Ouvre le Profil, puis la ligne demandée
    func ouvrirProfil(_ ligne: String? = nil, file: StaticString = #filePath, line: UInt = #line) {
        let profil = app.buttons["Profil"]
        XCTAssertTrue(profil.waitForExistence(timeout: 8), file: file, line: line)
        profil.tap()
        XCTAssertTrue(app.buttons["reglages-seances"].waitForExistence(timeout: 8), "Le Profil s'ouvre", file: file, line: line)
        guard let ligne else { return }
        scrollTo(app.buttons[ligne], max: 4)
        app.buttons[ligne].tap()
    }
    /// Page précédente, par la flèche
    func retour() { app.navigationBars.buttons.element(boundBy: 0).tap() }
    /// Glisse vers la droite depuis l'intérieur de la page (100 pt du bord). Vitesse `.default` : en `.fast`, ou doigt arrêté avant de lâcher,
    /// iOS remet souvent la page en place, sur toutes les pages (mesuré le 1/1 : 1 sur 3 en `.fast`, 15 sur 15 ainsi)
    func glisserRetour() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.6))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.6)), withVelocity: .default, thenHoldForDuration: 0)
    }
    /// Après une séance : XP, niveau et disque, s'ils viennent ; on s'arrête au résumé
    func passerRecompenses() {
        for id in ["fin-seance-continuer", "niveau-continuer", "disque-continuer"] {
            let b = app.buttons[id]
            guard b.waitForExistence(timeout: 4) else { continue }
            shot(id)
            b.tap()
        }
    }
    /// Étape `i` (0 pour la première) dépliée dans la liste de l'accueil
    func ouvrirEtape(_ i: Int, file: StaticString = #filePath, line: UInt = #line) {
        let e = app.buttons["etape-\(i)"]
        XCTAssertTrue(e.waitForExistence(timeout: 8), "Étape \(i + 1) absente de la liste", file: file, line: line)
        scrollTo(e, max: 6)
        // La flèche, à droite : les noms ouvrent leurs muscles, le numéro coche l'étape
        e.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["muscles-etape-\(i)"].waitForExistence(timeout: 8), "L'étape se déplie", file: file, line: line)
        sleep(1)
    }
    var etapeDepliee: Int? {
        let d = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'muscles-etape-'")).firstMatch
        return d.exists ? Int(d.identifier.dropFirst(14)) : nil
    }
    func fermerEtape() {
        guard let i = etapeDepliee else { return XCTFail("Aucune étape dépliée") }
        let e = app.buttons["etape-\(i)"]
        scrollTo(e, max: 6)
        e.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["muscles-etape-\(i)"].waitForNonExistence(timeout: 5))
    }
    /// Charge d'un exercice : toucher le poids, écrire, valider
    func noterCharge(_ kg: String, _ x: String) {
        app.buttons["charge-\(x)"].tap()
        let champ = app.alerts.textFields.firstMatch
        XCTAssertTrue(champ.waitForExistence(timeout: 6))
        champ.typeText(kg)
        app.alerts.buttons["OK"].tap()
    }
    /// Lancer le coach depuis l'étape dépliée (la première : « Démarrer », en haut)
    func lancerEtape(_ i: Int, file: StaticString = #filePath, line: UInt = #line) {
        ouvrirEtape(i, file: file, line: line)
        guard app.buttons["coach-\(i)"].exists else {
            for _ in 0..<3 where !app.buttons["demarrer"].isHittable { app.swipeDown() }
            return app.buttons["demarrer"].tap()
        }
        scrollTo(app.buttons["coach-\(i)"], max: 4)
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
