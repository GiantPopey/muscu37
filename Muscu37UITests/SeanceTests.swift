import XCTest

/// 2.14 : côtés gauche et droit, fin d'étape, abandon et restauration, séance finie toujours affichée, import, glaçon
final class SeanceUITests: RobotTestCase {
    func lancer(_ extra: [String] = [], attendre: String = "demarrer") {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"] + extra
        app.launch()
        XCTAssertTrue(app.buttons[attendre].waitForExistence(timeout: 10))
    }
    func enHaut() { for _ in 0..<6 { app.swipeDown() } }
    func un(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }
    func texte(_ t: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", t)).firstMatch
    }

    /// Fentes en 3/7 : gauche, changement, droite, repos ; « Fin » garde l'étape en partie, la reprend, puis l'efface
    func testCotesPuisFinDEtape() {
        lancer(["-auto37"])
        let basA = app.buttons["Bas 1"].firstMatch
        scrollTo(basA, max: 3)
        basA.tap()
        lancerEtape(2)
        let passer = app.buttons["etalonnage-passer"]
        XCTAssertTrue(passer.waitForExistence(timeout: 8))
        XCTAssertEqual(un("cote").label.uppercased(), "GAUCHE")
        passer.tap()
        XCTAssertTrue(un("decompte-depart").waitForExistence(timeout: 8))
        // Par coordonnées : le décompte de 3 s peut finir entre l'attente et le toucher
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.66)).tap()
        XCTAssertTrue(app.staticTexts["repetitions"].waitForExistence(timeout: 5), "Compte à rebours des répétitions")
        shot("cote-01-gauche")
        app.buttons["serie-finie"].tap()
        XCTAssertTrue(un("changement-cote").waitForExistence(timeout: 5), "Le temps de changer de jambe")
        shot("cote-02-changement")
        un("changement-cote").tap()
        XCTAssertTrue(app.buttons["serie-finie"].waitForExistence(timeout: 5))
        XCTAssertEqual(un("cote").label.uppercased(), "DROITE")
        shot("cote-03-droite")
        app.buttons["serie-finie"].tap()
        XCTAssertTrue(app.buttons["passer"].waitForExistence(timeout: 5), "Vrai repos après les deux jambes")
        XCTAssertTrue(texte("rép. · gauche").exists)
        shot("cote-04-repos")

        // Fin › Abandonner l'étape › Oui
        app.buttons["terminer-coach"].tap()
        let abandonner = app.buttons["Abandonner l'étape"].firstMatch
        XCTAssertTrue(abandonner.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Terminer et enregistrer la séance"].firstMatch.exists)
        shot("fin-01-menu")
        abandonner.tap()
        let oui = app.alerts.buttons["Oui, garder les séries faites"]
        XCTAssertTrue(oui.waitForExistence(timeout: 5))
        XCTAssertTrue(app.alerts.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '1 série faite'")).firstMatch.exists)
        shot("fin-02-enregistrer")
        oui.tap()
        XCTAssertTrue(un("bandeau").waitForExistence(timeout: 5))
        shot("fin-03-gardee")
        ouvrirEtape(2)
        XCTAssertTrue(texte("En partie").waitForExistence(timeout: 5))
        XCTAssertTrue(texte("Non fait").exists, "Mollets jamais commencés")
        shot("fin-04-en-partie")

        // Reprendre l'étape là où elle s'est arrêtée, puis l'effacer
        app.buttons["coach-2"].tap()
        XCTAssertTrue(texte("4 rép.").waitForExistence(timeout: 6), "L'étape reprend à la série de 4")
        app.buttons["terminer-coach"].tap()
        XCTAssertTrue(abandonner.waitForExistence(timeout: 5))
        abandonner.tap()
        let non = app.alerts.buttons["Non, effacer l'étape"]
        XCTAssertTrue(non.waitForExistence(timeout: 5))
        non.tap()
        XCTAssertTrue(un("bandeau").waitForExistence(timeout: 5))
        shot("fin-05-effacee")
        XCTAssertFalse(texte("En partie").exists, "L'étape est de nouveau à faire")
    }

    /// « Je n'y arrive plus » : résultats proposés sans rien toucher ; une réponse ouvre l'étape suivante, qui lance le coach
    func testArreterLEtapeNoteCeQuiEstFait() {
        lancer(["-auto37"])
        let basA = app.buttons["Bas 1"].firstMatch
        scrollTo(basA, max: 3)
        basA.tap()
        lancerEtape(2)
        let passer = app.buttons["etalonnage-passer"], fini = app.buttons["serie-finie"]
        XCTAssertTrue(passer.waitForExistence(timeout: 8))
        passer.tap()
        XCTAssertTrue(un("decompte-depart").waitForExistence(timeout: 8))
        // Par coordonnées : le décompte de 3 s peut finir entre l'attente et le toucher
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.66)).tap()
        XCTAssertTrue(fini.waitForExistence(timeout: 5))
        fini.tap()
        XCTAssertTrue(un("changement-cote").waitForExistence(timeout: 5))
        un("changement-cote").tap()
        XCTAssertTrue(fini.waitForExistence(timeout: 5))
        fini.tap()
        XCTAssertTrue(app.buttons["passer"].waitForExistence(timeout: 5))
        app.buttons["passer"].tap()
        if passer.waitForExistence(timeout: 2) {
            passer.tap()
            // Pendant le décompte, l'écran entier se touche pour partir : pas de boutons
            if un("decompte-depart").waitForExistence(timeout: 5) { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.66)).tap() }
        }
        let stop = app.buttons["je-n-y-arrive-plus"]
        XCTAssertTrue(stop.waitForExistence(timeout: 5))
        stop.tap()
        let arreter = app.alerts.buttons["Arrêter l'étape"]
        XCTAssertTrue(arreter.waitForExistence(timeout: 5))
        arreter.tap()
        let continuer = app.buttons["continuer-ressenti"]
        XCTAssertTrue(continuer.waitForExistence(timeout: 6))
        XCTAssertEqual(app.staticTexts["etape-finie"].label.uppercased(), "ÉTAPE 3 ARRÊTÉE")
        XCTAssertEqual(un("resultat-etape-fentesHack").label, "En partie", "Une série finie")
        XCTAssertEqual(un("resultat-etape-molletsSuperSquat").label, "Non fait", "Aucune série")
        shot("arreter-01-fiche")

        // Une touche suffit : l'étape suivante s'ouvre toute seule, puis lance le coach
        app.buttons["ressenti-fentesHack-1"].tap()
        let demarrer = app.buttons["demarrer-suivante"]
        XCTAssertTrue(demarrer.waitForExistence(timeout: 8), "L'étape suivante s'ouvre après la réponse")
        XCTAssertTrue(app.staticTexts["1 · En premier"].exists, "Le rond « 1 »")
        shot("arreter-02-etape-suivante")
        // Machine prise : une autre étape, puis retour à la première proposée
        for n in [5, 4] {
            app.buttons["autre-etape"].tap()
            let etape = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", "Étape \(n)")).firstMatch
            XCTAssertTrue(etape.waitForExistence(timeout: 5))
            etape.tap()
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Étape \(n)")).firstMatch.waitForExistence(timeout: 5))
        }
        // Leg curl : aucune charge connue, le bouton la demande et ouvre le clavier
        XCTAssertEqual(demarrer.label, "Indique la charge")
        demarrer.tap()
        let champ = app.alerts.textFields.firstMatch
        XCTAssertTrue(champ.waitForExistence(timeout: 8))
        champ.typeText("20")
        app.alerts.buttons["OK"].tap()
        XCTAssertTrue(app.buttons["J'y suis"].waitForExistence(timeout: 8))
        demarrer.tap()
        let reduire = app.buttons["fermer-coach"]
        XCTAssertTrue(reduire.waitForExistence(timeout: 8), "Le coach se lance sur l'étape suivante")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label ==[c] 'Étape 4'")).firstMatch.waitForExistence(timeout: 5))
        shot("arreter-03-coach-suivant")
        reduire.tap()
        ouvrirEtape(2)
        XCTAssertTrue(texte("En partie").waitForExistence(timeout: 5))
        shot("arreter-04-etape")
    }

    /// Coach réduit : la carte dit « Reprendre » ; abandonner demande confirmation ; « Restaurer » remet tout
    func testAbandonnerPuisRestaurer() {
        lancer()
        app.buttons["demarrer"].tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 8))
        app.buttons["fait"].tap()
        XCTAssertTrue(app.buttons["passer"].waitForExistence(timeout: 5))
        app.buttons["fermer-coach"].tap()
        let menu = app.buttons["reprendre"]
        XCTAssertTrue(menu.waitForExistence(timeout: 6), "Carte visible même coach réduit")
        shot("abandon-01-en-cours")
        XCTAssertFalse(app.buttons["demarrer"].exists, "Un seul bouton : « Reprendre »")
        // Mini-barre glissée vers la gauche : « Arrêter » demande quoi terminer, rien n'est enregistré sans réponse
        let mini = app.buttons["mini-coach"], bord = mini.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5))
        bord.press(forDuration: 0.05, thenDragTo: bord.withOffset(CGVector(dx: -110, dy: 0)))
        sleep(1)
        shot("abandon-01a-glissee")
        app.buttons["arreter-seance"].tap()
        XCTAssertTrue(app.buttons["Abandonner l'étape"].firstMatch.waitForExistence(timeout: 5))
        shot("abandon-01b-arreter")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        XCTAssertTrue(mini.exists)
        let abandonner = app.buttons["abandonner-seance"].firstMatch
        XCTAssertTrue(abandonner.waitForExistence(timeout: 5))
        scrollTo(abandonner, max: 6)
        shot("abandon-02-menu")
        abandonner.tap()
        let oui = app.alerts.buttons["Abandonner la séance"]
        XCTAssertTrue(oui.waitForExistence(timeout: 5), "Confirmation")
        shot("abandon-03-confirmer")
        oui.tap()
        let restaurer = app.buttons["restaurer-seance"]
        XCTAssertTrue(restaurer.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["mini-coach"].exists)
        XCTAssertFalse(menu.exists)
        shot("abandon-04-restaurer")
        // Glissée vers la gauche : « Supprimer » demande confirmation, « Annuler » ne perd rien
        let ligne = texte("Séance interrompue").coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        ligne.press(forDuration: 0.05, thenDragTo: ligne.withOffset(CGVector(dx: -160, dy: 0)))
        let supprimer = app.buttons["glisser-retirer"].firstMatch
        XCTAssertTrue(supprimer.waitForExistence(timeout: 5))
        shot("abandon-04b-supprimer")
        supprimer.tap()
        XCTAssertTrue(app.alerts.buttons["Supprimer"].waitForExistence(timeout: 5))
        app.alerts.buttons["Annuler"].tap()
        // Rouverte, puis refermée d'un toucher : « Restaurer » remarche
        ligne.press(forDuration: 0.05, thenDragTo: ligne.withOffset(CGVector(dx: -160, dy: 0)))
        XCTAssertTrue(supprimer.waitForExistence(timeout: 5))
        sleep(1)
        ligne.withOffset(CGVector(dx: -60, dy: 0)).tap()
        XCTAssertTrue(supprimer.waitForNonExistence(timeout: 5))
        restaurer.tap()
        XCTAssertTrue(app.buttons["reprendre"].waitForExistence(timeout: 5))
        XCTAssertFalse(restaurer.exists)
        shot("abandon-05-restauree")
        app.buttons["reprendre"].tap()
        XCTAssertTrue(app.buttons["terminer-coach"].waitForExistence(timeout: 6), "Le coach reprend")
    }

    /// Séance enregistrée : elle reste affichée, cochée ; « Séance suivante », retour par l'onglet, modification et « Refaire »
    func testSeanceEnregistreeResteAffichee() {
        lancer()
        // Les deux exercices de la première étape
        ouvrirEtape(0)
        for i in 0..<2 {
            app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'resultat-'")).element(boundBy: i).tap()
            XCTAssertTrue(app.buttons["enregistrer-resultat"].waitForExistence(timeout: 5))
            app.buttons["enregistrer-resultat"].tap()
            XCTAssertTrue(app.buttons["enregistrer-resultat"].waitForNonExistence(timeout: 5))
        }
        fermerEtape()
        let fin = app.buttons["terminer"]
        sleep(2)
        scrollTo(fin, max: 18)
        fin.tap()
        // Il reste des étapes : confirmation ; « Continuer la séance » n'enregistre rien
        let confirmer = app.alerts.buttons["Terminer et enregistrer"]
        XCTAssertTrue(confirmer.waitForExistence(timeout: 5))
        shot("finie-00-confirmer")
        app.alerts.buttons["Continuer la séance"].tap()
        XCTAssertTrue(confirmer.waitForNonExistence(timeout: 5))
        fin.tap()
        XCTAssertTrue(confirmer.waitForExistence(timeout: 5))
        confirmer.tap()
        passerRecompenses()
        XCTAssertTrue(app.staticTexts["seance-enregistree"].waitForExistence(timeout: 6))
        app.buttons["Terminé"].firstMatch.tap()
        sleep(1)
        enHaut()
        XCTAssertEqual(un("carte-titre").label, "Haut 1", "L'écran reste sur la séance faite")
        XCTAssertTrue(texte("Terminée").exists)
        XCTAssertTrue(app.buttons["Refaire"].firstMatch.exists || app.buttons["demarrer"].label.uppercased() == "REFAIRE")
        shot("finie-01-haut")
        let suivante = app.buttons["seance-suivante"]
        scrollTo(suivante, max: 4)
        XCTAssertTrue(suivante.label.contains("Bas 1"))
        XCTAssertFalse(fin.exists)
        XCTAssertTrue(app.buttons["seance-du-jour"].exists, "« Modifier » corrige la séance, pas le programme")
        let faite = app.buttons["etape-0"]
        XCTAssertTrue((faite.value as? String)?.hasPrefix("Validé") == true, "Résultat affiché")
        shot("finie-02-cochee")
        faite.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["enregistrer-seance"].waitForExistence(timeout: 5), "Toucher une ligne ouvre la modification")
        app.navigationBars.buttons["Annuler"].firstMatch.tap()
        enHaut()
        scrollTo(suivante, max: 4)
        suivante.tap()
        sleep(1)
        enHaut()
        XCTAssertTrue(un("carte-titre").waitForExistence(timeout: 5))
        XCTAssertEqual(un("carte-titre").label, "Bas 1")
        shot("finie-03-suivante")
        scrollTo(app.buttons["Haut 1"].firstMatch, max: 3)
        app.buttons["Haut 1"].firstMatch.tap()
        XCTAssertTrue(app.buttons["seance-du-jour"].waitForExistence(timeout: 5), "L'onglet ramène à la séance faite")
        enHaut()
        app.buttons["demarrer"].tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 8), "« Refaire » lance la même séance")
        app.buttons["fermer-coach"].tap()
        XCTAssertTrue(app.buttons["reprendre"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["seance-du-jour"].exists, "La liste repart à zéro")
        shot("finie-04-refaire")
    }

    /// En-tête du coach : séries finies sans les repos ; bord droit = série sautée, jamais comptée ; une série finie le reste en revenant en arrière
    func testCompteDesSeries() {
        lancer()
        app.buttons["demarrer"].tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 8))
        let compte = app.staticTexts["compte-series"], droite = app.buttons["bord-suivant"], gauche = app.buttons["bord-precedent"]
        XCTAssertEqual(compte.label, "0/8 séries")
        droite.tap()
        XCTAssertTrue(app.buttons["passer"].waitForExistence(timeout: 5))
        XCTAssertEqual(compte.label, "0/8 séries", "Série sautée : pas comptée")
        XCTAssertTrue(texte(" kg · Série 1/4").exists, "La charge suivante pendant le repos")
        app.buttons["passer"].tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 5))
        app.buttons["fait"].tap()
        XCTAssertTrue(app.buttons["passer"].waitForExistence(timeout: 5))
        XCTAssertEqual(compte.label, "1/8 séries")
        shot("compte-01-sautee-puis-faite")
        gauche.tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 5))
        XCTAssertEqual(compte.label, "1/8 séries", "Revenir en arrière ne retire rien")
        app.buttons["fait"].tap()
        XCTAssertTrue(app.buttons["passer"].waitForExistence(timeout: 5))
        XCTAssertEqual(compte.label, "1/8 séries", "Refaite : comptée une fois")
    }
}
