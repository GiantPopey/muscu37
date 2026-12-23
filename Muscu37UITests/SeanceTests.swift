import XCTest

/// 2.14 : côtés gauche et droit, fin d'étape, abandon et restauration, séance finie toujours affichée, import, glaçon
final class SeanceUITests: XCTestCase {
    private var app: XCUIApplication!

    private func lancer(_ extra: [String] = []) {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"] + extra
        app.launch()
        XCTAssertTrue(app.buttons["demarrer"].waitForExistence(timeout: 10))
    }
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
    private func jusqua(_ e: XCUIElement, _ max: Int = 14) {
        var n = 0
        while !(e.exists && e.isHittable) && n < max { app.swipeUp(); n += 1 }
    }
    private func enHaut() { for _ in 0..<6 { app.swipeDown() } }
    private func un(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }
    private func texte(_ t: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", t)).firstMatch
    }

    /// Fentes en 3/7 : gauche, changement, droite, repos ; « Fin » garde l'étape en partie, la reprend, puis l'efface
    func testCotesPuisFinDEtape() {
        lancer(["-auto37"])
        let basA = app.buttons["Bas A"].firstMatch
        jusqua(basA, 3)
        basA.tap()
        let coach = app.buttons["coach-2"]
        jusqua(coach)
        coach.tap()
        let passer = app.buttons["etalonnage-passer"]
        XCTAssertTrue(passer.waitForExistence(timeout: 8))
        XCTAssertEqual(un("cote").label.uppercased(), "GAUCHE")
        passer.tap()
        XCTAssertTrue(un("decompte-depart").waitForExistence(timeout: 4))
        un("decompte-depart").tap()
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
        jusqua(coach, 6)
        XCTAssertTrue(texte("En partie").waitForExistence(timeout: 5))
        XCTAssertTrue(texte("Non fait").exists, "Mollets jamais commencés")
        shot("fin-04-en-partie")

        // Reprendre l'étape là où elle s'est arrêtée, puis l'effacer
        coach.tap()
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

    /// « Je n'y arrive plus » : la fiche de fin propose « En partie » (séries finies) et « Non fait » (aucune série), sans rien toucher
    func testArreterLEtapeNoteCeQuiEstFait() {
        lancer(["-auto37"])
        let basA = app.buttons["Bas A"].firstMatch
        jusqua(basA, 3)
        basA.tap()
        let coach = app.buttons["coach-2"]
        jusqua(coach)
        coach.tap()
        let passer = app.buttons["etalonnage-passer"], fini = app.buttons["serie-finie"]
        XCTAssertTrue(passer.waitForExistence(timeout: 8))
        passer.tap()
        XCTAssertTrue(un("decompte-depart").waitForExistence(timeout: 4))
        un("decompte-depart").tap()
        XCTAssertTrue(fini.waitForExistence(timeout: 5))
        fini.tap()
        XCTAssertTrue(un("changement-cote").waitForExistence(timeout: 5))
        un("changement-cote").tap()
        XCTAssertTrue(fini.waitForExistence(timeout: 5))
        fini.tap()
        XCTAssertTrue(app.buttons["passer"].waitForExistence(timeout: 5))
        app.buttons["passer"].tap()
        if passer.waitForExistence(timeout: 2) { passer.tap() }
        let stop = app.buttons["je-n-y-arrive-plus"]
        XCTAssertTrue(stop.waitForExistence(timeout: 5))
        stop.tap()
        let arreter = app.alerts.buttons["Arrêter l'étape"]
        XCTAssertTrue(arreter.waitForExistence(timeout: 5))
        arreter.tap()
        let continuer = app.buttons["continuer-ressenti"]
        XCTAssertTrue(continuer.waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["En partie"].firstMatch.isSelected, "Une série finie : « En partie »")
        shot("arreter-01-fiche")
        jusqua(app.buttons["Non fait"].firstMatch, 4)
        XCTAssertTrue(app.buttons["Non fait"].firstMatch.isSelected, "Aucune série : « Non fait »")
        shot("arreter-02-non-fait")
        continuer.tap()
        XCTAssertTrue(continuer.waitForNonExistence(timeout: 5))
        sleep(1)
        jusqua(coach, 6)
        XCTAssertTrue(texte("En partie").waitForExistence(timeout: 5))
        shot("arreter-03-etape")
    }

    /// Coach réduit : la carte « Séance en cours » est là ; abandonner demande confirmation ; « Restaurer » remet tout
    func testAbandonnerPuisRestaurer() {
        lancer()
        app.buttons["demarrer"].tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 8))
        app.buttons["fait"].tap()
        XCTAssertTrue(app.buttons["passer"].waitForExistence(timeout: 5))
        app.buttons["fermer-coach"].tap()
        let menu = app.buttons["seance-en-cours-menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 6), "Carte visible même coach réduit")
        shot("abandon-01-en-cours")
        menu.tap()
        let abandonner = app.buttons["Abandonner la séance"].firstMatch
        XCTAssertTrue(abandonner.waitForExistence(timeout: 5))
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
        let rond = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'resultat-'")).firstMatch
        jusqua(rond, 6)
        rond.tap()
        XCTAssertTrue(app.buttons["enregistrer-resultat"].waitForExistence(timeout: 5))
        app.buttons["enregistrer-resultat"].tap()
        let fin = app.buttons["terminer"]
        sleep(2)
        jusqua(fin, 18)
        fin.tap()
        XCTAssertTrue(app.staticTexts["seance-enregistree"].waitForExistence(timeout: 6))
        app.buttons["Terminé"].firstMatch.tap()
        sleep(1)
        enHaut()
        XCTAssertTrue(texte("HAUT A").exists, "L'écran reste sur la séance faite")
        XCTAssertTrue(texte("1/").exists)
        XCTAssertTrue(app.buttons["Refaire"].firstMatch.exists || app.buttons["demarrer"].label.uppercased() == "REFAIRE")
        shot("finie-01-haut")
        let suivante = app.buttons["seance-suivante"]
        jusqua(suivante, 4)
        XCTAssertTrue(suivante.label.contains("Bas A"))
        XCTAssertFalse(fin.exists)
        app.swipeUp(velocity: .slow)
        XCTAssertTrue(texte("Toutes les séries réussies").exists, "Résultat affiché")
        shot("finie-02-cochee")
        rond.tap()
        XCTAssertTrue(app.buttons["enregistrer-seance"].waitForExistence(timeout: 5), "Toucher une ligne ouvre la modification")
        app.navigationBars.buttons["Annuler"].firstMatch.tap()
        enHaut()
        jusqua(suivante, 4)
        suivante.tap()
        sleep(1)
        enHaut()
        XCTAssertTrue(texte("BAS A").waitForExistence(timeout: 5))
        shot("finie-03-suivante")
        jusqua(app.buttons["Haut A"].firstMatch, 3)
        app.buttons["Haut A"].firstMatch.tap()
        XCTAssertTrue(app.buttons["seance-du-jour"].waitForExistence(timeout: 5), "L'onglet ramène à la séance faite")
        enHaut()
        app.buttons["demarrer"].tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 8), "« Refaire » lance la même séance")
        app.buttons["fermer-coach"].tap()
        XCTAssertTrue(app.buttons["reprendre"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["seance-du-jour"].exists, "La liste repart à zéro")
        shot("finie-04-refaire")
    }

    /// Importer : le sélecteur de fichiers s'ouvre ; « Coller » lit une sauvegarde sans l'afficher
    func testImporter() {
        UIPasteboard.general.string = #"{"v":2,"logs":[{"id":"2026-12-01-lun","date":"2026-12-01","day":"lun","week":"A","entries":[{"ex":"squat","fmt":"4×5","kg":80,"ok":true}]}]}"#
        lancer()
        app.buttons["Profil"].tap()
        let fichier = app.buttons["importer-fichier"]
        _ = app.buttons["reglages"].waitForExistence(timeout: 5)
        jusqua(fichier)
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
        jusqua(modifier, 6)
        modifier.tap()
        let moins = app.buttons["retirer-poulPecs"]
        XCTAssertTrue(moins.waitForExistence(timeout: 5))
        moins.tap()
        app.buttons["Dans le programme"].firstMatch.tap()
        let ajouter = app.buttons.matching(NSPredicate(format: "label CONTAINS '2e exercice'")).firstMatch
        XCTAssertTrue(ajouter.waitForExistence(timeout: 5))
        ajouter.tap()
        let creer = app.buttons["Créer mon exercice"].firstMatch
        jusqua(creer, 20)
        // Jusqu'au bout de la page : sinon le bouton peut être à moitié sous la barre de recherche flottante d'iOS 26
        app.swipeUp()
        shot("creer-00-bibliotheque")
        creer.tap()
        let nom = app.textFields["nouvel-exercice-nom"]
        XCTAssertTrue(nom.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["nouvel-exercice-creer"].isEnabled, "Il faut un nom")
        nom.tap()
        nom.typeText("Fente test")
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
        XCTAssertTrue(app.staticTexts["serie-glacon-attente"].waitForExistence(timeout: 5), "Glaçon acheté : il faut de nouveau 300 XP")
        XCTAssertFalse(glacon.isEnabled)
        shot("glacon-03-achete")
    }
}
