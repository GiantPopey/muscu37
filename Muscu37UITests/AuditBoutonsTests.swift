import XCTest

/// Audit du 20/12 : chaque bouton est touché et son effet vérifié (pas seulement sa présence)
final class AuditBoutonsTests: RobotTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
    }

    /// Le badge de niveau ouvre les Rangs
    func testNiveauOuvreLesRangs() {
        let niveau = app.buttons["niveau"].firstMatch
        XCTAssertTrue(niveau.waitForExistence(timeout: 8))
        niveau.tap()
        let rang = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'rang-'")).firstMatch
        XCTAssertTrue(rang.waitForExistence(timeout: 5), "Les Rangs s'affichent")
        shot("audit-01-niveau-rangs")
        // Récompenses, même sans aucun disque : par le rond de l'en-tête ; les disques et le défi, puis les barres
        let disques = app.buttons["disques"]
        XCTAssertTrue(disques.waitForExistence(timeout: 8))
        disques.tap()
        XCTAssertTrue(app.descendants(matching: .any)["disques-semaine"].firstMatch.waitForExistence(timeout: 8), "le disque ouvre les récompenses")
        XCTAssertTrue(app.descendants(matching: .any)["defi"].firstMatch.exists, "le défi de la semaine")
        XCTAssertFalse(app.buttons["onglet-rangs"].exists, "pas de barre du bas sur une page ouverte")
        shot("audit-01b-disques")
        app.buttons["recompenses-1"].tap()
        XCTAssertTrue(app.buttons["barre-acier"].waitForExistence(timeout: 8), "« Barres » montre les barres")
        shot("audit-01c-barres")
        retour()
        // Barre du bas : retoucher l'onglet ouvert revient en haut ; chaque onglet ouvre sa page
        let rangs = app.buttons["onglet-rangs"], premier = app.descendants(matching: .any)["rang-1"].firstMatch
        XCTAssertTrue(rangs.waitForExistence(timeout: 8))
        XCTAssertTrue(rangs.isSelected)
        let y = premier.frame.minY
        app.swipeUp()
        XCTAssertLessThan(premier.frame.minY, y - 80)
        shot("audit-01d-barre-du-bas")
        rangs.tap()
        sleep(1)
        XCTAssertEqual(premier.frame.minY, y, accuracy: 3, "retour en haut")
        app.buttons["onglet-progres"].tap()
        XCTAssertTrue(app.buttons["progres-charges"].waitForExistence(timeout: 8))
        app.buttons["onglet-aujourdhui"].tap()
        XCTAssertTrue(app.buttons["demarrer"].waitForExistence(timeout: 8))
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
        app.buttons["Mois"].firstMatch.tap()
        shot("audit-03-calendrier-mois")
        prec.tap()
        XCTAssertTrue(retour.waitForExistence(timeout: 8), "Période précédente : le lien de retour apparaît")
        shot("audit-03-calendrier-precedent")
        retour.tap()
        XCTAssertTrue(retour.waitForNonExistence(timeout: 8), "Retour à aujourd'hui")
        suiv.tap()
        XCTAssertTrue(retour.waitForExistence(timeout: 8), "Période suivante : le lien de retour apparaît")
    }

    /// Réglages : ajouter une absence, ajouter une étape au programme, masquer la bulle d'aide
    func testReglagesAbsenceEtapeAide() {
        ouvrirProfil("absences")
        let ajouter = app.buttons["ajouter-absence"]
        XCTAssertTrue(ajouter.waitForExistence(timeout: 5))
        ajouter.tap()
        let enregistrer = app.buttons["enregistrer-absence"]
        XCTAssertTrue(enregistrer.waitForExistence(timeout: 5), "La fiche d'absence s'ouvre")
        enregistrer.tap()
        XCTAssertTrue(app.staticTexts["En ce moment"].waitForExistence(timeout: 5), "L'absence est enregistrée")
        shot("audit-04-absence")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let modifier = app.buttons["reglages-seances"]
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

        scrollTo(app.buttons["reglages-aide"], max: 4)
        app.buttons["reglages-aide"].tap()
        let aide = app.switches["bouton-aide"]
        XCTAssertTrue(aide.waitForExistence(timeout: 5))
        scrollTo(aide)
        let avant = aide.value as? String
        aide.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()  // l'interrupteur, à droite de la ligne
        XCTAssertNotEqual(aide.value as? String, avant, "L'interrupteur de la bulle d'aide change")
    }

    /// Bibliothèque : « Vélo tranquille » et « Vélo fractionné » créent chacun une étape de cardio, pas une étape 3/7
    func testAjouterLesDeuxVelos() {
        ouvrirProfil()
        let modifier = app.buttons["reglages-seances"]
        XCTAssertTrue(modifier.waitForExistence(timeout: 5))
        modifier.tap()
        XCTAssertTrue(app.navigationBars.buttons["Annuler"].waitForExistence(timeout: 5))
        for (nom, detail) in [("Vélo tranquille", "allure tranquille"), ("Vélo fractionné", "1 min fort")] {
            let etape = app.buttons["ajouter-etape"]
            scrollTo(etape, max: 15)
            etape.tap()
            let cardio = app.scrollViews.buttons["Cardio"].firstMatch
            XCTAssertTrue(cardio.waitForExistence(timeout: 5))
            // Dernier filtre, hors de l'écran : la rangée se fait glisser
            app.buttons["Bras"].firstMatch.swipeLeft()
            cardio.tap()
            // Le nom exact : les traits de l'éditeur, dessous, s'appellent « Réorganiser Vélo tranquille »
            let tuile = app.buttons[nom].firstMatch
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
        app.alerts.buttons["Quitter"].tap()
        XCTAssertTrue(modifier.waitForExistence(timeout: 5))
    }

    // MARK: 2e passe (21/12)

    /// Séance passée : « Supprimer la séance » demande confirmation, « Annuler » ferme sans rien changer, « Enregistrer » ferme et garde la séance
    func testSeancePasseeAnnulerEnregistrerSupprimer() {
        app.terminate()
        app.launchArguments.append("-rangs-debloques")
        app.launch()
        XCTAssertTrue(app.buttons["demarrer"].waitForExistence(timeout: 8))
        app.buttons["onglet-progres"].tap()
        let toutes = app.buttons["progres-seances"]
        XCTAssertTrue(toutes.waitForExistence(timeout: 8))
        scrollTo(toutes)
        toutes.tap()
        let ligne = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'toutes-'")).firstMatch
        XCTAssertTrue(ligne.waitForExistence(timeout: 8), "« Toutes les séances » liste les séances")
        let avant = ligne.label
        ligne.tap()
        let enregistrer = app.buttons["enregistrer-seance"]
        XCTAssertTrue(enregistrer.waitForExistence(timeout: 5))
        let supprimer = app.buttons["Supprimer la séance"]
        scrollTo(supprimer, max: 15)
        supprimer.tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5), "Supprimer demande confirmation")
        shot("audit2-01-supprimer-confirmation")
        app.alerts.buttons["Annuler"].tap()
        app.navigationBars.buttons["Annuler"].firstMatch.tap()
        XCTAssertTrue(ligne.waitForExistence(timeout: 5), "Annuler ferme la séance")
        XCTAssertEqual(ligne.label, avant)
        ligne.tap()
        XCTAssertTrue(enregistrer.waitForExistence(timeout: 5))
        enregistrer.tap()
        XCTAssertTrue(ligne.waitForExistence(timeout: 5), "Enregistrer ferme la séance")
        XCTAssertEqual(ligne.label, avant, "Rien n'est perdu")

        // Un changement : glisser vers la droite ou « Annuler » demande avant de le perdre
        ligne.tap()
        XCTAssertTrue(app.buttons["exercice-0"].waitForExistence(timeout: 8))
        app.buttons["exercice-0"].tap()
        // Un ressenti : les charges de cet historique d'essai dépassent 500 kg, « + » n'y fait rien
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'ressenti-'")).element(boundBy: 1).tap()
        let question = app.alerts["Quitter sans enregistrer ?"]
        let garder = app.buttons["enregistrer-exercice"]
        // Un glissement parti d'un bouton pose la question, sans toucher ce bouton
        let bord = garder.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        bord.press(forDuration: 0.05, thenDragTo: bord.withOffset(CGVector(dx: 190, dy: 0)))
        XCTAssertTrue(question.waitForExistence(timeout: 8), "Glisser depuis « Enregistrer » n'enregistre pas")
        question.buttons["Continuer"].tap()
        XCTAssertTrue(question.waitForNonExistence(timeout: 8))
        garder.tap()
        XCTAssertTrue(garder.waitForNonExistence(timeout: 8))
        let rangee = app.buttons["exercice-1"].coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        rangee.press(forDuration: 0.05, thenDragTo: rangee.withOffset(CGVector(dx: 220, dy: 0)))
        XCTAssertTrue(question.waitForExistence(timeout: 8), "Glisser demande avant de perdre le changement")
        shot("audit2-02-quitter")
        question.buttons["Continuer"].tap()
        XCTAssertTrue(question.waitForNonExistence(timeout: 8))
        app.navigationBars.buttons["Annuler"].firstMatch.tap()
        XCTAssertTrue(question.waitForExistence(timeout: 8))
        question.buttons["Quitter"].tap()
        XCTAssertTrue(enregistrer.waitForNonExistence(timeout: 8))
        XCTAssertEqual(ligne.label, avant)

        // Sans changement, glisser vers la droite ferme la séance
        ligne.tap()
        XCTAssertTrue(app.buttons["exercice-1"].waitForExistence(timeout: 8))
        sleep(1)
        rangee.press(forDuration: 0.05, thenDragTo: rangee.withOffset(CGVector(dx: 220, dy: 0)))
        XCTAssertTrue(enregistrer.waitForNonExistence(timeout: 8), "Glisser ferme la séance")
        shot("audit2-02-enregistree")
    }

    /// Barre des séries du coach : « Aller à cette série », « Recommencer cette série » et les ronds 3-7 déplacent bien la série en cours
    func testCoachAllerRefaireSerie() {
        lancerEtape(1)
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 6))
        // Cases de la barre, dans l'ordre (une par série, repos exclus)
        let cases = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'serie-'"))
        XCTAssertGreaterThan(cases.count, 5)
        let enCours = { (k: Int) in (cases.element(boundBy: k).value as? String) == "En cours" }
        XCTAssertTrue(enCours(0))
        cases.element(boundBy: 4).tap()
        let aller = app.buttons["aller-serie"]
        XCTAssertTrue(aller.waitForExistence(timeout: 5))
        shot("audit2-03-aller-serie")
        aller.tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 5))
        XCTAssertTrue(enCours(4), "Aller à cette série : la 5e série est en cours")
        XCTAssertEqual(cases.element(boundBy: 0).value as? String, "À faire", "Série sautée : pas « Faite »")
        app.buttons["fait"].tap()
        XCTAssertTrue(app.buttons["passer"].waitForExistence(timeout: 5))
        cases.element(boundBy: 4).tap()
        let refaire = app.buttons["refaire-serie"]
        XCTAssertTrue(refaire.waitForExistence(timeout: 5))
        refaire.tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 5))
        XCTAssertTrue(enCours(4), "Recommencer : retour à la 5e série")
        cases.element(boundBy: 0).tap()
        XCTAssertTrue(aller.waitForExistence(timeout: 5))
        aller.tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 5))
        XCTAssertTrue(enCours(0))
        let rond = app.buttons["reps-5"]
        XCTAssertTrue(rond.waitForExistence(timeout: 5))
        rond.tap()
        XCTAssertFalse(rond.isEnabled, "Le rond touché devient la série en cours")
        shot("audit2-04-rond-5")
    }

    /// Photo de profil : la toucher ouvre le recadrage ; « Annuler » le ferme, « Choisir » l'enregistre
    func testPhotoRecadrer() {
        app.terminate()
        app.launchArguments.append("-photo")
        app.launch()
        let profil = app.buttons["Profil"]
        XCTAssertTrue(profil.waitForExistence(timeout: 8))
        profil.tap()
        let photo = app.buttons["Photo de profil"].firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 5))
        photo.tap()
        let choisir = app.buttons["choisir-cadrage"]
        XCTAssertTrue(choisir.waitForExistence(timeout: 5), "Toucher la photo ouvre le recadrage")
        app.buttons["Annuler"].firstMatch.tap()
        XCTAssertTrue(choisir.waitForNonExistence(timeout: 5))
        XCTAssertTrue(photo.waitForExistence(timeout: 5))
        XCTAssertFalse(choisir.exists, "Annuler ferme le recadrage")
        photo.tap()
        XCTAssertTrue(choisir.waitForExistence(timeout: 5))
        app.swipeLeft()
        shot("audit2-05-recadrage")
        choisir.tap()
        XCTAssertTrue(photo.waitForExistence(timeout: 5))
        XCTAssertFalse(choisir.exists, "Choisir ferme le recadrage")
        shot("audit2-06-photo-recadree")
    }

    /// Réinitialiser : rien de coché = bouton inactif ; cocher puis effacer demande confirmation et efface. Exporter ouvre le partage.
    func testReinitialiserEtExporter() {
        ouvrirProfil("reglages-donnees")
        let reset = app.buttons["reinitialiser"]
        scrollTo(reset, max: 15)
        reset.tap()
        let effacer = app.buttons["effacer-selection"]
        XCTAssertTrue(effacer.waitForExistence(timeout: 5))
        XCTAssertFalse(effacer.isEnabled, "Rien de coché : rien à effacer")
        // « Exporter d'abord » ouvre la feuille d'export par-dessus, puis on revient ici
        app.buttons["exporter-avant"].tap()
        XCTAssertTrue(app.buttons["exporter-selection"].waitForExistence(timeout: 8), "Exporter d'abord ouvre l'export")
        app.navigationBars["Exporter"].buttons["fermer"].tap()
        XCTAssertTrue(app.buttons["exporter-selection"].waitForNonExistence(timeout: 8))
        app.switches["donnees-rappels"].coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertTrue(effacer.isEnabled)
        effacer.tap()
        XCTAssertTrue(app.alerts.buttons["Effacer"].waitForExistence(timeout: 5), "Confirmation avant d'effacer")
        shot("audit2-07-effacer-confirmation")
        app.alerts.buttons["Effacer"].tap()
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        XCTAssertFalse(effacer.exists, "Effacer ferme la feuille")

        let exporter = app.buttons["exporter"]
        scrollTo(exporter, max: 15)
        exporter.tap()
        let selection = app.buttons["exporter-selection"]
        XCTAssertTrue(selection.waitForExistence(timeout: 5))
        selection.tap()
        let partage = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == 'ActivityListView' OR label IN {'Copier', 'Copy', 'Enregistrer dans Fichiers', 'Save to Files'}")).firstMatch
        XCTAssertTrue(partage.waitForExistence(timeout: 8), "Exporter la sélection ouvre le partage")
        shot("audit2-08-partage")
    }
}
