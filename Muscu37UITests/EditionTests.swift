import XCTest

/// Retirer / ajouter un exercice (aujourd'hui seulement ou dans le programme) et tempo d'un exercice : chaque bouton touché, son effet vérifié
final class EditionTests: RobotTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-tempo-test", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
    }

    /// Glisser la rangée vers la gauche depuis la ligne de texte, au-dessus du résultat
    private func ouvrirLigne(_ x: String) {
        if etapeDepliee != 1 { ouvrirEtape(1) }
        let rond = app.buttons["resultat-\(x)"]
        XCTAssertTrue(rond.waitForExistence(timeout: 8))
        scrollTo(rond)
        let depart = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: rond.frame.midX, dy: rond.frame.minY - 8))
        depart.press(forDuration: 0.05, thenDragTo: depart.withOffset(CGVector(dx: -170, dy: 0)))
    }

    /// Une étape de la liste : glissée un peu, « Retirer » apparaît ; tirée à fond, la question s'ouvre toute seule
    func testGlisserUneEtape() {
        let titre = app.staticTexts["Les 6 étapes"], ligne = app.buttons["etape-2"]
        XCTAssertTrue(ligne.waitForExistence(timeout: 8))
        scrollTo(ligne)
        let p = ligne.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5))
        p.press(forDuration: 0.05, thenDragTo: p.withOffset(CGVector(dx: -90, dy: 0)))
        let retirer = app.buttons["glisser-retirer"].firstMatch
        XCTAssertTrue(retirer.waitForExistence(timeout: 5))
        sleep(1)
        shot("glisser-01-ouverte")
        ligne.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).tap()
        XCTAssertTrue(retirer.waitForNonExistence(timeout: 5), "Toucher la ligne la referme")
        p.press(forDuration: 0.05, thenDragTo: p.withOffset(CGVector(dx: -300, dy: 0)))
        let aujourdhui = app.buttons["Pour la séance d'aujourd'hui seulement"].firstMatch
        XCTAssertTrue(aujourdhui.waitForExistence(timeout: 5), "À fond : comme toucher « Retirer »")
        shot("glisser-02-question")
        XCTAssertTrue(titre.exists)
        aujourdhui.tap()
        XCTAssertTrue(app.staticTexts["Les 5 étapes"].waitForExistence(timeout: 5))
        shot("glisser-03-annuler")
        app.buttons["annuler-geste"].tap()
        XCTAssertTrue(titre.waitForExistence(timeout: 5), "« Annuler » remet l'étape")
        // « Ajouter » : l'exercice choisi devient l'étape d'après
        p.press(forDuration: 0.05, thenDragTo: p.withOffset(CGVector(dx: -110, dy: 0)))
        let ajouter = app.buttons["glisser-ajouter"].firstMatch
        XCTAssertTrue(ajouter.waitForExistence(timeout: 5))
        sleep(1)
        ajouter.tap()
        let tuile = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Shrugs'")).firstMatch
        XCTAssertTrue(tuile.waitForExistence(timeout: 8), "La bibliothèque s'ouvre")
        var n = 0
        while !tuile.isHittable && n < 8 { app.swipeUp(); n += 1 }
        tuile.tap()
        XCTAssertTrue(aujourdhui.waitForExistence(timeout: 8), "Aujourd'hui seulement, ou dans le programme")
        shot("glisser-04-ajouter")
        aujourdhui.tap()
        XCTAssertTrue(app.staticTexts["Les 7 étapes"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["nom-shrugs"].exists)
        app.buttons["annuler-geste"].tap()
        XCTAssertTrue(titre.waitForExistence(timeout: 5))
    }

    /// Un exercice se tire de partout : son dessin, l'espace vide, sa charge (qui ne s'ouvre pas)
    func testGlisserUnExerciceDePartout() {
        ouvrirEtape(1)
        let rond = app.buttons["resultat-poulPecs"], charge = app.buttons["charge-poulPecs"], plus = app.buttons["charge-plus-poulPecs"]
        XCTAssertTrue(rond.waitForExistence(timeout: 8))
        scrollTo(rond)
        let y = rond.frame.midY, retirer = app.buttons["glisser-retirer"].firstMatch
        let zero = app.coordinate(withNormalizedOffset: .zero)
        for (nom, x, tire) in [("espace vide", (plus.frame.maxX + rond.frame.minX) / 2, CGFloat(-150)), ("charge", charge.frame.midX, -130), ("dessin", 62, -56)] {
            let p = zero.withOffset(CGVector(dx: x, dy: y))
            p.press(forDuration: 0.05, thenDragTo: p.withOffset(CGVector(dx: tire, dy: 0)), withVelocity: .fast, thenHoldForDuration: 0)
            XCTAssertTrue(retirer.waitForExistence(timeout: 5), "Tiré depuis : \(nom)")
            XCTAssertFalse(app.alerts.firstMatch.exists, "Tirer ne touche pas la charge")
            sleep(1)
            zero.withOffset(CGVector(dx: 120, dy: y)).tap()
            XCTAssertTrue(retirer.waitForNonExistence(timeout: 5), "Refermée après : \(nom)")
            sleep(1)
        }
        // Après des glissements, la page défile toujours, doigt posé sur la ligne ou sur sa charge
        for x in [charge.frame.midX, 62, (plus.frame.maxX + rond.frame.minX) / 2] {
            for sens in [CGFloat(-120), 120] {
                let avant = rond.frame.midY, p = zero.withOffset(CGVector(dx: x, dy: avant))
                p.press(forDuration: 0.05, thenDragTo: p.withOffset(CGVector(dx: 0, dy: sens)), withVelocity: .slow, thenHoldForDuration: 0.1)
                XCTAssertGreaterThan(abs(rond.frame.midY - avant), 40, "La page défile")
            }
        }
    }

    /// Au programme : glisser, « Retirer », aujourd'hui seulement ; la pastille « Modifiée aujourd'hui » remet l'étape
    func testRetirerAujourdhuiPuisRemettre() {
        ouvrirLigne("poulPecs")
        let retirer = app.buttons["glisser-retirer"].firstMatch
        XCTAssertTrue(retirer.waitForExistence(timeout: 5), "Le glissement montre « Retirer »")
        XCTAssertTrue(app.buttons["glisser-tempo"].firstMatch.exists, "Exercice 3/7 mesuré : « Tempo » aussi")
        shot("edition-01-glisse")
        retirer.tap()
        let aujourdhui = app.buttons["Pour la séance d'aujourd'hui seulement"].firstMatch
        XCTAssertTrue(aujourdhui.waitForExistence(timeout: 5))
        shot("edition-02-question")
        aujourdhui.tap()
        let pastille = app.buttons["modifiee-1"]
        XCTAssertTrue(pastille.waitForExistence(timeout: 5), "L'étape porte « Modifiée aujourd'hui »")
        XCTAssertFalse(app.buttons["resultat-poulPecs"].exists, "L'écarté n'est plus dans la séance")
        shot("edition-03-sans-ecarte")
        pastille.tap()
        let remettre = app.alerts.buttons["Remettre"]
        XCTAssertTrue(remettre.waitForExistence(timeout: 5))
        remettre.tap()
        XCTAssertTrue(app.buttons["resultat-poulPecs"].waitForExistence(timeout: 5), "L'écarté revient")
        XCTAssertFalse(pastille.exists)
        ouvrirLigne("poulPecs")
        app.buttons["glisser-tempo"].firstMatch.tap()
        XCTAssertTrue(app.alerts.buttons["Réinitialiser"].waitForExistence(timeout: 8), "« Tempo » pose sa question")
        app.alerts.buttons["Annuler"].tap()
    }

    /// La roue de la 2e étape ouvre ses réglages, sous la liste
    private func regler() {
        let roue = app.buttons["regler-1"]
        XCTAssertTrue(roue.waitForExistence(timeout: 5))
        roue.tap()
        sleep(1)
    }
    /// « Annuler » avec des changements : la question, puis « Quitter »
    private func quitter() {
        app.navigationBars.buttons["Annuler"].firstMatch.tap()
        let oui = app.alerts.buttons["Quitter"]
        XCTAssertTrue(oui.waitForExistence(timeout: 5), "Des changements : on demande avant de les perdre")
        oui.tap()
        XCTAssertTrue(app.navigationBars["Programme"].waitForNonExistence(timeout: 5))
    }

    /// Éditeur : glisser une ligne la supprime, les traits la déplacent, glisser la page vers la droite demande d'abord
    func testEditeurGlisserEtDeplacer() {
        let modifier = app.buttons["Modifier"].firstMatch
        scrollTo(modifier, max: 6)
        modifier.tap()
        let premiere = app.staticTexts["Développé incliné haltères"].firstMatch, derniere = app.buttons["regler-4"], face = app.staticTexts["Face pull"].firstMatch
        XCTAssertTrue(derniere.waitForExistence(timeout: 5))
        let p = premiere.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        p.press(forDuration: 0.05, thenDragTo: p.withOffset(CGVector(dx: -110, dy: 0)))
        let supprimer = app.buttons["glisser-retirer"].firstMatch
        XCTAssertTrue(supprimer.waitForExistence(timeout: 5), "La ligne glissée montre « Supprimer »")
        sleep(1)
        shot("editeur-01-glisse")
        supprimer.tap()
        XCTAssertTrue(premiere.waitForNonExistence(timeout: 5), "L'étape est partie")
        sleep(1)
        // La nouvelle première étape descend sous la suivante, par ses traits
        let pecs = app.staticTexts["Écarté à la poulie haute"].firstMatch, tirage = app.staticTexts["Curl marteau aux haltères"].firstMatch
        shot("editeur-02-supprimee")
        XCTAssertLessThan(pecs.frame.minY, tirage.frame.minY)
        let y = app.buttons["regler-0"].frame.midY, zero = app.coordinate(withNormalizedOffset: .zero), x = app.frame.width - 42
        zero.withOffset(CGVector(dx: x, dy: y)).press(forDuration: 0.6, thenDragTo: zero.withOffset(CGVector(dx: x, dy: y + 120)), withVelocity: .slow, thenHoldForDuration: 0.4)
        sleep(1)
        shot("editeur-03-deplacee")
        XCTAssertGreaterThan(pecs.frame.minY, tirage.frame.minY, "Les traits changent l'ordre")
        XCTAssertTrue(face.exists)
        // Vers la droite : la question, comme « Annuler »
        let bas = app.buttons["enregistrer-programme"].coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: -0.6))
        bas.press(forDuration: 0.05, thenDragTo: bas.withOffset(CGVector(dx: 230, dy: 0)))
        let rester = app.alerts.buttons["Continuer"]
        XCTAssertTrue(rester.waitForExistence(timeout: 5), "Glisser vers la droite demande avant de perdre les changements")
        rester.tap()
        quitter()
    }

    /// Modifier : « − » pose la question ; aujourd'hui seulement = barré + ↺ ; dans le programme = parti ; ajout d'un 2e exercice = même question
    func testEditeurRetirerAjouter() {
        let modifier = app.buttons["Modifier"].firstMatch
        scrollTo(modifier, max: 6)
        modifier.tap()
        let moins = app.buttons["retirer-poulPecs"]
        regler()
        XCTAssertTrue(moins.waitForExistence(timeout: 5))
        moins.tap()
        let aujourdhui = app.buttons["Pour la séance d'aujourd'hui seulement"].firstMatch
        XCTAssertTrue(aujourdhui.waitForExistence(timeout: 5), "Le « − » pose la question")
        aujourdhui.tap()
        let remettre = app.buttons["remettre-poulPecs"]
        XCTAssertTrue(remettre.waitForExistence(timeout: 5), "Retiré aujourd'hui : barré, avec ↺")
        shot("edition-04-editeur-barre")
        remettre.tap()
        XCTAssertTrue(moins.waitForExistence(timeout: 5), "↺ remet l'exercice")
        XCTAssertFalse(remettre.exists)
        moins.tap()
        app.buttons["Retirer du programme"].firstMatch.tap()
        XCTAssertFalse(moins.waitForExistence(timeout: 2), "Dans le programme : l'exercice est parti")
        let ajouter = app.buttons.matching(NSPredicate(format: "label CONTAINS '2e exercice'")).firstMatch
        XCTAssertTrue(ajouter.waitForExistence(timeout: 5))
        ajouter.tap()
        let tuile = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Shrugs'")).firstMatch
        var n = 0
        while !(tuile.exists && tuile.isHittable) && n < 10 { app.swipeUp(); n += 1 }
        tuile.tap()
        let programme = app.buttons["Dans le programme"].firstMatch
        XCTAssertTrue(programme.waitForExistence(timeout: 5), "L'ajout d'un 2e exercice pose la même question")
        shot("edition-05-ajout-question")
        programme.tap()
        XCTAssertTrue(app.buttons["retirer-shrugs"].waitForExistence(timeout: 5), "Shrugs ajouté à l'étape")
        // Exercice ajouté pour aujourd'hui seulement : le « − » ne propose que « aujourd'hui seulement »
        app.buttons["retirer-shrugs"].tap()
        app.buttons["Retirer du programme"].firstMatch.tap()
        XCTAssertFalse(app.buttons["retirer-shrugs"].waitForExistence(timeout: 2), "Shrugs retiré du programme")
        ajouter.tap()
        n = 0
        while !(tuile.exists && tuile.isHittable) && n < 10 { app.swipeUp(); n += 1 }
        tuile.tap()
        XCTAssertTrue(aujourdhui.waitForExistence(timeout: 5))
        aujourdhui.tap()
        XCTAssertTrue(app.buttons["retirer-shrugs"].waitForExistence(timeout: 5), "Shrugs ajouté pour aujourd'hui")
        app.buttons["retirer-shrugs"].tap()
        XCTAssertTrue(aujourdhui.waitForExistence(timeout: 5), "Le « − » pose la question")
        XCTAssertFalse(app.buttons["Retirer du programme"].exists, "Pas de « Retirer du programme » pour un exercice ajouté aujourd'hui")
        shot("edition-06-retrait-du-jour")
        aujourdhui.tap()
        XCTAssertFalse(app.buttons["retirer-shrugs"].waitForExistence(timeout: 2), "Shrugs retiré pour aujourd'hui")
        quitter()
    }

    /// « Revenir au programme d'usine » : « Annuler » garde le programme modifié, « Enregistrer » l'applique
    func testProgrammeDUsine() {
        let modifier = app.buttons["Modifier"].firstMatch, moins = app.buttons["retirer-poulPecs"]
        let usine = app.buttons["programme-usine"]
        func ouvrir() { scrollTo(modifier, max: 6); modifier.tap(); XCTAssertTrue(app.navigationBars["Programme"].waitForExistence(timeout: 5)) }
        func demanderUsine() {
            scrollTo(usine, max: 15)
            usine.tap()
            let oui = app.sheets.buttons["Revenir au programme d'usine"].firstMatch
            let popover = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != 'programme-usine'", "Revenir au programme d'usine")).firstMatch
            XCTAssertTrue(popover.waitForExistence(timeout: 5) || oui.exists)
            shot("usine-01-question")
            (popover.exists ? popover : oui).tap()
        }
        ouvrir()
        regler()
        XCTAssertTrue(moins.waitForExistence(timeout: 5))
        moins.tap()
        app.buttons["Retirer du programme"].firstMatch.tap()
        app.buttons["enregistrer-programme"].tap()
        ouvrir()
        demanderUsine()
        quitter()
        ouvrir()
        regler()
        XCTAssertFalse(moins.waitForExistence(timeout: 2), "« Annuler » : le programme modifié est intact")
        demanderUsine()
        app.buttons["enregistrer-programme"].tap()
        ouvrir()
        regler()
        XCTAssertTrue(moins.waitForExistence(timeout: 5), "« Enregistrer » : le programme d'usine est revenu")
        shot("usine-02-revenu")
    }

    /// Tempo d'un exercice : par glissement (C), dans « Résultat » (B), et depuis Réglages › Pendant la séance (A)
    func testTempoDUnExercice() {
        ouvrirLigne("poulPecs")
        let tempo = app.buttons["glisser-tempo"].firstMatch
        XCTAssertTrue(tempo.waitForExistence(timeout: 5))
        tempo.tap()
        XCTAssertTrue(app.alerts.buttons["Réinitialiser"].waitForExistence(timeout: 5))
        shot("edition-06-tempo-alerte")
        app.alerts.buttons["Réinitialiser"].tap()
        ouvrirLigne("poulPecs")
        XCTAssertTrue(app.buttons["glisser-retirer"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["glisser-tempo"].firstMatch.exists, "Tempo remis à zéro : plus de bouton « Tempo »")

        let rond = app.buttons["resultat-curlBarre"]
        scrollTo(rond)
        rond.tap()
        let lien = app.buttons["resultat-tempo"]
        XCTAssertTrue(lien.waitForExistence(timeout: 5), "« Résultat » montre le tempo appris")
        shot("edition-07-resultat-tempo")
        lien.tap()
        app.alerts.buttons["Réinitialiser"].tap()
        XCTAssertFalse(lien.waitForExistence(timeout: 2), "Remis à zéro : la ligne disparaît")
        app.buttons["Annuler"].firstMatch.tap()
        fermerEtape()

        app.buttons["Profil"].tap()
        let reset = app.buttons["reinitialiser"]
        scrollTo(reset, max: 15)
        reset.tap()
        XCTAssertTrue(app.switches["donnees-reglages"].waitForExistence(timeout: 5), "Ligne « Réglages »")
        app.navigationBars.buttons["Annuler"].firstMatch.tap()
        // Le tempo d'un exercice est rangé avec les autres réglages de la séance
        let reglages = app.buttons["reglages"]
        var n = 0
        while !(reglages.exists && reglages.isHittable) && n < 12 { app.swipeDown(); n += 1 }
        reglages.tap()
        let seance = app.buttons["reglages-pendant"]
        XCTAssertTrue(seance.waitForExistence(timeout: 5))
        seance.tap()
        let ligne = app.buttons["tempo-exercice"]
        scrollTo(ligne)
        ligne.tap()
        let leg = app.buttons["tempo-legExt"]
        XCTAssertTrue(leg.waitForExistence(timeout: 5), "La liste montre les exercices mesurés")
        shot("edition-08-liste-tempo")
        leg.tap()
        app.alerts.buttons["Réinitialiser"].tap()
        XCTAssertFalse(leg.waitForExistence(timeout: 2), "L'exercice sort de la liste")
    }
}
