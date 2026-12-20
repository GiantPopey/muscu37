import XCTest

/// Audit du 20/12 : chaque bouton est touché et son effet vérifié (pas seulement sa présence)
final class AuditBoutonsTests: XCTestCase {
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

    private func scrollTo(_ e: XCUIElement, max: Int = 10) {
        var n = 0
        while !(e.exists && e.isHittable) && n < max { app.swipeUp(); n += 1 }
    }

    private func ouvrirReglages() {
        let profil = app.buttons["Profil"]
        XCTAssertTrue(profil.waitForExistence(timeout: 8))
        profil.tap()
        let reglages = app.buttons["reglages"]
        XCTAssertTrue(reglages.waitForExistence(timeout: 5))
        reglages.tap()
    }

    /// Le badge de niveau ouvre les Rangs
    func testNiveauOuvreLesRangs() {
        let niveau = app.buttons["niveau"].firstMatch
        XCTAssertTrue(niveau.waitForExistence(timeout: 8))
        niveau.tap()
        let rang = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'rang-'")).firstMatch
        XCTAssertTrue(rang.waitForExistence(timeout: 5), "Les Rangs s'affichent")
        shot("audit-01-niveau-rangs")
    }

    /// Le « ? » de l'en-tête ouvre le mémo de la méthode
    func testMemoOuvreLaMethode() {
        let aide = app.buttons["aide"]
        XCTAssertTrue(aide.waitForExistence(timeout: 8))
        aide.tap()
        let titre = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'méthode 3/7'")).firstMatch
        XCTAssertTrue(titre.waitForExistence(timeout: 5), "Le mémo s'ouvre")
        shot("audit-02-memo")
    }

    /// Calendrier des progrès : période précédente, retour à aujourd'hui, période suivante
    func testCalendrierPrecedentSuivant() {
        let onglet = app.buttons["Progrès"]
        XCTAssertTrue(onglet.waitForExistence(timeout: 8))
        onglet.tap()
        // Le lien de retour est dans le bloc identifié « cal-date » : on le trouve par son texte
        let prec = app.buttons["cal-prec"], suiv = app.buttons["cal-suiv"]
        let retour = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Revenir à aujourd'")).firstMatch
        XCTAssertTrue(prec.waitForExistence(timeout: 5))
        XCTAssertFalse(retour.exists, "Sur la période actuelle, pas de lien de retour")
        prec.tap()
        XCTAssertTrue(retour.waitForExistence(timeout: 3), "Période précédente : le lien de retour apparaît")
        shot("audit-03-calendrier-precedent")
        retour.tap()
        XCTAssertTrue(retour.waitForNonExistence(timeout: 3), "Retour à aujourd'hui")
        suiv.tap()
        XCTAssertTrue(retour.waitForExistence(timeout: 3), "Période suivante : le lien de retour apparaît")
    }

    /// Réglages : ajouter une absence, ajouter une étape au programme, masquer la bulle d'aide
    func testReglagesAbsenceEtapeAide() {
        ouvrirReglages()

        let absences = app.buttons["absences"]
        XCTAssertTrue(absences.waitForExistence(timeout: 5))
        absences.tap()
        let ajouter = app.buttons["ajouter-absence"]
        XCTAssertTrue(ajouter.waitForExistence(timeout: 5))
        ajouter.tap()
        let enregistrer = app.buttons["enregistrer-absence"]
        XCTAssertTrue(enregistrer.waitForExistence(timeout: 5), "La fiche d'absence s'ouvre")
        enregistrer.tap()
        XCTAssertTrue(app.staticTexts["Prévues et en cours"].waitForExistence(timeout: 5), "L'absence est enregistrée")
        shot("audit-04-absence")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let modifier = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Modifier les séances'")).firstMatch
        XCTAssertTrue(modifier.waitForExistence(timeout: 5))
        modifier.tap()
        // Liste paresseuse : le bouton n'existe qu'une fois affiché, en bas
        let etape = app.buttons["ajouter-etape"]
        XCTAssertTrue(app.navigationBars.buttons["Annuler"].waitForExistence(timeout: 5))
        scrollTo(etape, max: 15)
        XCTAssertTrue(etape.exists)
        etape.tap()
        XCTAssertTrue(app.navigationBars["Nouvelle étape"].waitForExistence(timeout: 5), "La bibliothèque d'exercices s'ouvre")
        shot("audit-05-nouvelle-etape")
        app.navigationBars["Nouvelle étape"].buttons["Fermer"].tap()
        // Fermer l'éditeur sans rien changer
        let annuler = app.navigationBars.buttons["Annuler"].firstMatch
        XCTAssertTrue(annuler.waitForExistence(timeout: 5))
        annuler.tap()

        let aide = app.switches["bouton-aide"]
        XCTAssertTrue(aide.waitForExistence(timeout: 5))
        scrollTo(aide)
        let avant = aide.value as? String
        aide.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()  // l'interrupteur, à droite de la ligne
        XCTAssertNotEqual(aide.value as? String, avant, "L'interrupteur de la bulle d'aide change")
    }

    /// Bibliothèque : « Vélo tranquille » et « Vélo fractionné » créent chacun une étape de cardio, pas une étape 3/7
    func testAjouterLesDeuxVelos() {
        ouvrirReglages()
        let modifier = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Modifier les séances'")).firstMatch
        XCTAssertTrue(modifier.waitForExistence(timeout: 5))
        modifier.tap()
        XCTAssertTrue(app.navigationBars.buttons["Annuler"].waitForExistence(timeout: 5))
        for (nom, detail) in [("Vélo tranquille", "allure tranquille"), ("Vélo fractionné", "1 min fort")] {
            let etape = app.buttons["ajouter-etape"]
            scrollTo(etape, max: 15)
            etape.tap()
            let cardio = app.scrollViews.buttons["Cardio"].firstMatch
            XCTAssertTrue(cardio.waitForExistence(timeout: 5))
            cardio.tap()
            let tuile = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", nom)).firstMatch
            XCTAssertTrue(tuile.waitForExistence(timeout: 5), "\(nom) dans la bibliothèque")
            if nom == "Vélo tranquille" { shot("velo-a-bibliotheque") }
            tuile.tap()
            let programme = app.buttons["Dans le programme"].firstMatch
            XCTAssertTrue(programme.waitForExistence(timeout: 5))
            programme.tap()
            // La nouvelle étape est la dernière, juste au-dessus de « Ajouter une étape » (le type exact est vérifié en test unitaire)
            scrollTo(etape, max: 15)
            XCTAssertTrue(app.staticTexts[nom].exists, "L'étape \(nom) est créée")
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", detail)).firstMatch.exists, "\(nom) : étape de cardio")
            shot("velo-b-etape-" + (nom == "Vélo tranquille" ? "tranquille" : "fractionne"))
        }
        app.navigationBars.buttons["Annuler"].firstMatch.tap()
    }

    /// « Dernière : … » sous la carte, et le toucher ouvre cette séance
    func testLigneDerniereSeance() {
        app.terminate()
        app.launchArguments.append("-rangs-debloques")
        app.launch()
        let ligne = app.buttons["derniere-seance"]
        XCTAssertTrue(ligne.waitForExistence(timeout: 8), "La ligne de la dernière séance s'affiche")
        XCTAssertTrue(ligne.label.hasPrefix("Dernière"))
        shot("derniere-01-ligne")
        ligne.tap()
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 5), "La séance s'ouvre")
        shot("derniere-02-seance")
    }
}
