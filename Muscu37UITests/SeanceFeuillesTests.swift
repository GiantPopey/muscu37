import XCTest

/// Feuilles autour de la séance : reprise, retour, charges, import, exercice créé, glaçon
extension SeanceUITests {
    /// Autre séance en cours : la question nomme les deux séances et propose de l'abandonner sans la perdre
    func testAutreSeanceEnCours() {
        lancer()
        app.buttons["demarrer"].tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 8))
        app.buttons["fait"].tap()
        app.buttons["fermer-coach"].tap()
        // Haut 2 : toutes les charges de sa 1re étape sont connues
        let autre = app.buttons["Haut 2"].firstMatch
        XCTAssertTrue(app.buttons["reprendre"].waitForExistence(timeout: 6))
        scrollTo(autre, max: 3)
        autre.tap()
        enHaut()
        app.buttons["demarrer"].tap()
        let abandonner = app.buttons["L'abandonner (restaurable 24 h)"].firstMatch
        XCTAssertTrue(abandonner.waitForExistence(timeout: 5))
        XCTAssertTrue(texte("Haut 1 est en cours").exists)
        shot("conflit-01-question")
        abandonner.tap()
        XCTAssertTrue(app.buttons["terminer-coach"].waitForExistence(timeout: 8), "Haut 2 démarre")
        app.buttons["fermer-coach"].tap()
        XCTAssertTrue(app.buttons["restaurer-seance"].waitForExistence(timeout: 6), "Haut 1 est restaurable")
    }

    /// Écrans rares : séance continuée sans l'appli (cocher puis continuer), retour après une pause, charges à revoir
    func testSeanceContinueeSansLAppli() {
        lancer(["-rattrapage"], attendre: "rattrapage-continuer")
        let continuer = app.buttons["rattrapage-continuer"], etape = app.switches["rattrapage-1"]
        XCTAssertTrue(etape.waitForExistence(timeout: 8))
        XCTAssertTrue(continuer.isHittable && app.buttons["rattrapage-enregistrer"].isHittable, "Les boutons se voient sans défiler")
        XCTAssertEqual(continuer.label, "Reprendre où j'en étais")
        shot("rattrapage-01-rien")
        let cocher = { (k: Int) in
            let e = self.app.switches["rattrapage-\(k)"]
            // Au-dessus des boutons fixes : dessous, le toucher irait au bouton
            var n = 0
            while !(e.exists && e.frame.maxY < self.app.buttons["rattrapage-enregistrer"].frame.minY - 80) && n < 6 { self.app.swipeUp(velocity: .slow); n += 1 }
            e.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        }
        cocher(1)
        XCTAssertEqual(continuer.label, "Reprendre à l'étape 3")
        let kg = app.textFields["rattrapage-kg-curlBarre"]
        XCTAssertTrue(kg.waitForExistence(timeout: 8))
        ecrire("25", dans: kg)
        app.buttons["OK"].firstMatch.tap()
        shot("rattrapage-02-une-etape")
        for k in 2...5 { cocher(k) }
        XCTAssertTrue(continuer.waitForNonExistence(timeout: 8), "Tout est coché : il ne reste qu'à enregistrer")
        shot("rattrapage-03-tout")
        cocher(5)
        XCTAssertTrue(continuer.waitForExistence(timeout: 8))
        XCTAssertEqual(continuer.label, "Reprendre à l'étape 6")
        continuer.tap()
        XCTAssertTrue(app.buttons["terminer-coach"].waitForExistence(timeout: 8), "Le coach s'ouvre directement")
        XCTAssertTrue(texte("Allure tranquille").exists || texte("ALLURE TRANQUILLE").exists, "à la première étape qui reste")
        shot("rattrapage-04-coach")
        app.buttons["fermer-coach"].tap()
        ouvrirEtape(1)
        let charge = app.buttons["charge-curlBarre"]
        XCTAssertEqual(charge.value as? String, "25 kg", "La charge saisie est gardée")
        shot("rattrapage-05-gardee")
    }

    /// Rien fait pendant l'absence : un seul toucher rouvre le coach
    func testReprendreSansRienCocher() {
        lancer(["-rattrapage"], attendre: "rattrapage-continuer")
        app.buttons["rattrapage-continuer"].tap()
        XCTAssertTrue(app.staticTexts["compte-series"].waitForExistence(timeout: 8))
        XCTAssertTrue(texte("Étape 2").exists || texte("ÉTAPE 2").exists, "1re étape pas encore faite")
    }

    /// Séance restée ouverte plus de 6 h : fermée à l'ouverture, l'app montre son résumé au lieu de planter
    func testOuvrirAvecUneSeanceOubliee() {
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-oubliee", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        XCTAssertTrue(app.staticTexts["seance-enregistree"].waitForExistence(timeout: 15), "Résumé de la séance fermée toute seule")
        XCTAssertTrue(texte("Haut 1").exists)
        shot("oubliee-01-resume")
        app.buttons["Terminé"].firstMatch.tap()
        XCTAssertTrue(app.buttons["seance-du-jour"].waitForExistence(timeout: 8), "La séance est gardée, cochée")
        // Une autre séance ensuite : toucher le numéro déplie toujours l'étape
        let bas = app.buttons["Bas 1"].firstMatch
        scrollTo(bas, max: 3)
        bas.tap()
        ouvrirEtape(1)
        shot("oubliee-02-bas-1")
    }

    /// Toucher le numéro : l'étape est cochée, on répond au ressenti et elle passe au vert ; « Fermer » n'enregistre rien
    func testCocherUneEtapeParSonNumero() {
        lancer()
        let numero = app.buttons["numero-0"]
        scrollTo(numero, max: 4)
        numero.tap()
        XCTAssertTrue(app.staticTexts["etape-finie"].waitForExistence(timeout: 6))
        shot("cocher-01-ressenti")
        app.buttons["Fermer"].firstMatch.tap()
        XCTAssertTrue(numero.waitForExistence(timeout: 5), "Rien n'est enregistré")
        numero.tap()
        app.buttons["ressenti-devInc-1"].tap()
        app.buttons["ressenti-tirageHoriz-1"].tap()
        XCTAssertTrue(numero.waitForNonExistence(timeout: 8), "L'étape est faite")
        XCTAssertTrue((app.buttons["etape-0"].value as? String ?? "").contains("Validé"))
        shot("cocher-02-faite")
        // Le même geste la décoche ; « Annuler » la recoche
        let fait = app.buttons["decocher-0"]
        XCTAssertTrue(fait.waitForExistence(timeout: 12))
        fait.tap()
        XCTAssertTrue(numero.waitForExistence(timeout: 5), "Décochée")
        app.buttons["annuler-geste"].tap()
        XCTAssertTrue(fait.waitForExistence(timeout: 5), "Recochée")
    }

    func testRetourApresUnePause() {
        lancer(["-retour"])
        XCTAssertTrue(texte("jours sans séance").waitForExistence(timeout: 8))
        shot("retour-01-pause")
        app.buttons["fermer"].firstMatch.tap()
        XCTAssertTrue(app.buttons["demarrer"].waitForExistence(timeout: 5))
    }

    func testChargesARevoir() {
        lancer(["-charges"])
        let carte = app.buttons.matching(NSPredicate(format: "label CONTAINS 'à revoir'")).firstMatch
        scrollTo(carte, max: 4)
        shot("charges-01-carte")
        carte.tap()
        let garder = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Garder'")).firstMatch
        XCTAssertTrue(garder.waitForExistence(timeout: 5))
        shot("charges-02-fiche")
        garder.tap()
        XCTAssertTrue(texte("Charge gardée").waitForExistence(timeout: 5))
        app.buttons["Terminé"].firstMatch.tap()
        XCTAssertTrue(carte.waitForNonExistence(timeout: 5))
    }

    /// Importer : le sélecteur de fichiers s'ouvre ; « Coller » lit une sauvegarde sans l'afficher
    func testImporter() {
        UIPasteboard.general.string = #"{"v":2,"logs":[{"id":"2026-12-01-lun","date":"2026-12-01","day":"lun","week":"A","entries":[{"ex":"squat","fmt":"4×5","kg":80,"ok":true}]}]}"#
        lancer()
        app.buttons["Profil"].tap()
        let fichier = app.buttons["importer-fichier"]
        _ = app.buttons["reglages"].waitForExistence(timeout: 5)
        scrollTo(fichier)
        fichier.tap()
        let annuler = app.buttons.matching(NSPredicate(format: "label IN {'Annuler', 'Cancel', 'Fermer', 'Close'}")).firstMatch
        XCTAssertTrue(annuler.waitForExistence(timeout: 20), "Le sélecteur de fichiers s'ouvre")
        annuler.tap()
        XCTAssertTrue(fichier.waitForExistence(timeout: 5))
        shot("import-01-lignes")
        un("importer-coller").tap()
        XCTAssertTrue(texte("1 séance importée.").waitForExistence(timeout: 8))
        shot("import-02-importee")
    }

    /// Créer un exercice « un côté à la fois » depuis la bibliothèque
    func testCreerExerciceUnCote() {
        lancer()
        let modifier = app.buttons["Modifier"].firstMatch
        scrollTo(modifier, max: 6)
        modifier.tap()
        let roue = app.buttons["regler-1"], moins = app.buttons["retirer-poulPecs"]
        XCTAssertTrue(roue.waitForExistence(timeout: 5))
        roue.tap()
        XCTAssertTrue(moins.waitForExistence(timeout: 5))
        moins.tap()
        app.buttons["Retirer du programme"].firstMatch.tap()
        let ajouter = app.buttons.matching(NSPredicate(format: "label CONTAINS '2e exercice'")).firstMatch
        XCTAssertTrue(ajouter.waitForExistence(timeout: 5))
        ajouter.tap()
        let creer = app.buttons["Créer mon exercice"].firstMatch
        XCTAssertTrue(creer.waitForExistence(timeout: 5))
        shot("creer-00-bibliotheque")
        creer.tap()
        let nom = app.textFields["nouvel-exercice-nom"]
        XCTAssertTrue(nom.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["nouvel-exercice-creer"].isEnabled, "Il faut un nom")
        ecrire("Fente test", dans: nom)
        // « Annuler » demande avant de perdre le nom
        app.navigationBars["Nouvel exercice"].buttons["Annuler"].tap()
        app.alerts.buttons["Continuer"].tap()
        let cote = app.switches["nouvel-exercice-cote"]
        cote.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(cote.value as? String, "1")
        shot("creer-01-un-cote")
        app.buttons["nouvel-exercice-creer"].tap()
        let programme = app.buttons["Dans le programme"].firstMatch
        XCTAssertTrue(programme.waitForExistence(timeout: 6))
        programme.tap()
        XCTAssertTrue(texte("Fente test").waitForExistence(timeout: 5))
    }

    /// Glaçon : bouton plein quand on peut l'acheter, niveau d'arrivée annoncé, achat fait
    func testAcheterUnGlacon() {
        lancer(["-flamme-une"])
        app.buttons["serie"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["serie-titre"].waitForExistence(timeout: 5))
        let glacon = app.buttons["serie-acheter-glacon"]
        // Une séance parfaite de 8 étapes : 320 XP, niveau 2, rang 1
        XCTAssertTrue(glacon.exists)
        XCTAssertTrue(glacon.isEnabled)
        shot("glacon-01-plein")
        glacon.tap()
        let acheter = app.buttons["Acheter"].firstMatch
        XCTAssertTrue(acheter.waitForExistence(timeout: 5))
        XCTAssertTrue(texte("Tu passeras au niveau 1").exists, "Niveau d'arrivée annoncé")
        shot("glacon-02-confirmer")
        acheter.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Bientôt un glaçon'")).firstMatch.waitForExistence(timeout: 5), "Il faut de nouveau 300 XP")
        XCTAssertFalse(glacon.isEnabled)
        shot("glacon-03-achete")
    }
}
