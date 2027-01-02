import XCTest

final class ParcoursTests: RobotTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
    }

    private func byId(_ prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).firstMatch
    }

    func testParcoursComplet() {
        // 1. Écran Aujourd'hui (après l'écran d'ouverture)
        let demarrer = app.buttons["demarrer"]
        XCTAssertTrue(demarrer.waitForExistence(timeout: 8))
        shot("01-aujourdhui")

        // 2. Coach : série, repos, pause, +15 s, passer, fermer
        demarrer.tap()
        let fait = app.buttons["fait"]
        XCTAssertTrue(fait.waitForExistence(timeout: 6))
        shot("02-coach-serie")
        fait.tap()
        let pause = app.buttons["pause"]
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        sleep(1)
        shot("03-coach-repos")
        pause.tap()
        sleep(1)
        shot("04-coach-pause")
        if app.buttons["+15 s"].exists { app.buttons["+15 s"].tap() }
        app.buttons["passer"].tap()
        XCTAssertTrue(fait.waitForExistence(timeout: 5))
        // La flèche réduit le coach : la séance continue dans la mini-barre
        app.buttons["fermer-coach"].tap()
        XCTAssertTrue(app.buttons["mini-coach"].waitForExistence(timeout: 6))
        shot("04b-mini-coach")
        XCTAssertTrue(app.buttons["reprendre"].waitForExistence(timeout: 6))

        // 3. Résultat d'un exercice : en partie, avec ressenti
        ouvrirEtape(0)
        let rond = byId("resultat-")
        XCTAssertTrue(rond.waitForExistence(timeout: 5))
        rond.tap()
        let partiel = app.buttons["option-part"]
        XCTAssertTrue(partiel.waitForExistence(timeout: 5))
        partiel.tap()
        let ressenti = app.buttons["ressenti-2"]
        scrollTo(ressenti, max: 4)
        if ressenti.exists { ressenti.tap() }
        shot("05-resultat")
        app.buttons["enregistrer-resultat"].tap()
        XCTAssertTrue(app.buttons["enregistrer-resultat"].waitForNonExistence(timeout: 5))
        fermerEtape()

        // 4. Profil et son du minuteur
        app.swipeDown(); app.swipeDown()
        let profil = app.buttons["Profil"]
        XCTAssertTrue(profil.waitForExistence(timeout: 5))
        profil.tap()
        let pendant = app.buttons["reglages-pendant"], son = app.buttons["reglages-son"]
        XCTAssertTrue(pendant.waitForExistence(timeout: 5))
        shot("06-profil")
        scrollTo(app.descendants(matching: .any)["version-app"], max: 3)
        XCTAssertTrue(app.descendants(matching: .any)["version-app"].exists, "La version de l'app doit apparaître dans les réglages")
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'compilation'")).firstMatch.exists, "La version seule")
        pendant.tap()
        XCTAssertTrue(son.waitForExistence(timeout: 5))
        son.tap()
        XCTAssertTrue(app.switches["Son"].waitForExistence(timeout: 5))
        shot("07-son")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(son.waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(pendant.waitForExistence(timeout: 5))
        app.navigationBars["Profil"].buttons["fermer"].tap()

        // 5. Enregistrer la séance
        let fin = app.buttons["terminer"]
        scrollTo(fin)
        fin.tap()
        app.alerts.buttons["Terminer et enregistrer"].tap()
        passerRecompenses()
        XCTAssertTrue(app.staticTexts["seance-enregistree"].waitForExistence(timeout: 6))
        // Moins de la moitié des étapes : la fin de séance dit pourquoi elle ne compte pas pour la flamme
        XCTAssertTrue(app.descendants(matching: .any)["flamme-ne-compte-pas"].firstMatch.exists, "explication de la séance qui ne compte pas")
        shot("08-seance-enregistree")
        app.buttons["Terminé"].tap()
        if app.buttons["Continuer"].waitForExistence(timeout: 8) { app.buttons["Continuer"].tap() }

        // 6. Rangs
        app.buttons["onglet-rangs"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["rang-1"].firstMatch.waitForExistence(timeout: 5))
        shot("09-rangs")

        // 7. Progrès : calendrier et pesée
        app.buttons["onglet-progres"].tap()
        XCTAssertTrue(app.buttons["Mois"].waitForExistence(timeout: 5))
        shot("10-calendrier")
        // Vue Année : toucher un mois ouvre la vue Mois sur ce mois
        app.buttons["Année"].tap()
        let mars = app.buttons["annee-mois-3"]
        XCTAssertTrue(mars.waitForExistence(timeout: 5))
        mars.tap()
        XCTAssertTrue(app.buttons["Mois"].isSelected, "La vue Mois doit s'ouvrir")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH[c] 'mars'")).firstMatch.waitForExistence(timeout: 8))
        // Vue Mois : toucher un jour ouvre la vue Jour
        let jour = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'jour-'")).element(boundBy: 9)
        XCTAssertTrue(jour.waitForExistence(timeout: 8))
        jour.tap()
        XCTAssertTrue(app.buttons["Jour"].isSelected, "Toucher un jour du mois ouvre la vue Jour")
        // Balayer vers la gauche : le jour suivant
        let titre = app.buttons["cal-date"], avant = titre.label
        let carte = titre.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 4))
        carte.press(forDuration: 0.05, thenDragTo: carte.withOffset(CGVector(dx: -180, dy: 0)))
        XCTAssertNotEqual(titre.label, avant, "Balayer change de jour")
        // Vue Semaine : toucher un jour prévu (la semaine prochaine en a toujours) ouvre aussi la vue Jour
        app.buttons["Semaine"].tap()
        app.buttons["cal-aujourdhui"].tap()
        app.buttons["cal-suiv"].tap()
        let jourSemaine = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'semaine-'")).element(boundBy: 2)
        XCTAssertTrue(jourSemaine.waitForExistence(timeout: 8))
        jourSemaine.tap()
        XCTAssertTrue(app.buttons["Jour"].isSelected, "Toucher un jour de la semaine ouvre la vue Jour")
        XCTAssertTrue(app.buttons["demarrer-prevue"].waitForExistence(timeout: 5), "Une séance prévue se démarre d'ici")
        shot("11-jour-prevu")
        // Chaque ligne ouvre sa page ; retour d'iOS
        let ligne = app.buttons["progres-poids"]
        scrollTo(ligne)
        ligne.tap()
        let poids = app.textFields["Poids en kg"]
        XCTAssertTrue(poids.waitForExistence(timeout: 8))
        ecrire("72", dans: poids)
        app.buttons["Ajouter"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH '72 kg'")).firstMatch.waitForExistence(timeout: 8), "La pesée est ajoutée")
        shot("11-progres")
    }
}

/// Page Rangs : ouverture rapide et défilement sans à-coups, mesurés image par image dans l'app
final class RangsPerformanceTests: XCTestCase {
    func testRangsOuvertureEtDefilement() throws { try mesurer(cas: "debutant") }
    /// Même mesure quand tous les rangs sont débloqués : images en couleur et animation du rang 10
    func testRangsTousDebloques() throws { try mesurer(cas: "tous-debloques", ["-rangs-debloques"]) }

    private func mesurer(cas: String, _ extra: [String] = []) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest", "-probe", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"] + extra
        app.launch()
        XCTAssertTrue(app.buttons["onglet-rangs"].waitForExistence(timeout: 10))
        sleep(2)   // images préparées au lancement

        let t0 = Date()
        app.buttons["onglet-rangs"].tap()
        let probe = app.staticTexts["frame-probe"]
        XCTAssertTrue(probe.waitForExistence(timeout: 5))
        let open = Date().timeIntervalSince(t0)
        print("MESURE rangs \(cas) ouverture=\(String(format: "%.2f", open))s")
        XCTAssertLessThan(open, 2.5, "La page Rangs met trop de temps à s'ouvrir")

        let scroll = app.scrollViews.firstMatch
        for _ in 0..<4 { scroll.swipeUp(velocity: .fast) }
        for _ in 0..<4 { scroll.swipeDown(velocity: .fast) }
        // La sonde publie son résultat 30 s après l'ouverture de la page
        let done = NSPredicate(format: "label BEGINSWITH 'n=' AND label != 'n=0'")
        _ = XCTWaiter.wait(for: [expectation(for: done, evaluatedWith: probe)], timeout: 45)
        let summary = probe.label
        print("MESURE rangs \(cas) defilement \(summary)")
        let parts = Dictionary(uniqueKeysWithValues: summary.split(separator: " ").compactMap { p -> (String, Int)? in
            let kv = p.split(separator: "="); guard kv.count == 2, let v = Int(kv[1]) else { return nil }
            return (String(kv[0]), v)
        })
        XCTAssertGreaterThan(parts["n", default: 0], 60, "Pas assez d'images mesurées")
        // Sur le simulateur de GitHub (sans GPU) les seuils restent larges ; ils attrapent les vrais blocages
        XCTAssertLessThanOrEqual(parts["p95", default: 999], 40, "Défilement saccadé (95e centile trop haut)")
        XCTAssertLessThanOrEqual(parts["max", default: 999], 250, "Blocage pendant le défilement")
    }
    /// Toucher un perso le fait poser ; un glisser qui commence sur un perso fait quand même défiler la page
    func testToucherUnPersoNeBloquePasLeDefilement() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        XCTAssertTrue(app.buttons["onglet-rangs"].waitForExistence(timeout: 10))
        app.buttons["onglet-rangs"].tap()
        let badge = app.descendants(matching: .any)["rang-2"]
        XCTAssertTrue(badge.waitForExistence(timeout: 5))
        badge.tap()
        badge.tap()   // deuxième toucher pendant la pose : pas de blocage
        XCTAssertTrue(badge.exists)
        let y0 = badge.frame.minY
        badge.swipeUp()
        sleep(1)
        XCTAssertLessThan(badge.frame.minY, y0 - 80, "Le glisser commencé sur un perso n'a pas fait défiler la page")
    }
}

/// Échauffement : un chrono qui monte, sans « +15 s » ni « Passer le repos » ; « Fait » mène à la 1re vraie série
final class EchauffementTests: RobotTestCase {
    private func lancer() {
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-warmup", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        XCTAssertTrue(app.buttons["demarrer"].waitForExistence(timeout: 8))
        app.buttons["demarrer"].tap()
        XCTAssertTrue(app.buttons["echauffement-fait"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["passer"].exists, "Pas de « Passer le repos » pendant l'échauffement")
    }
    private func texte(_ s: String) -> XCUIElement {
        app.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] %@", s)).firstMatch
    }
    func testChronoQuiMonteEtFait() {
        lancer()
        XCTAssertTrue(texte("haut du corps").exists, "Échauffement du haut du corps en début de séance du haut")
        XCTAssertTrue(app.descendants(matching: .any)["conseils-echauffement"].exists, "Conseils affichés")
        XCTAssertTrue(texte("5 à 10 min").exists, "Durée conseillée affichée, sans objectif imposé")
        XCTAssertFalse(app.buttons["+15 s"].exists, "Pas de « +15 s » sur un chrono qui monte")
        let chrono = app.staticTexts["chrono"]
        XCTAssertTrue(chrono.label.hasPrefix("0:0"), "Le chrono part de 0:00 : \(chrono.label)")
        sleep(3)
        XCTAssertTrue(chrono.label.hasPrefix("0:0") && chrono.label != "0:00", "Le chrono monte : \(chrono.label)")
        shot("echauffement-01-chrono")
        app.buttons["pause"].tap()
        let pause = app.buttons["pause"], etat = { (t: String) in self.expectation(for: NSPredicate(format: "label == %@", t), evaluatedWith: pause) }
        wait(for: [etat("Reprendre")], timeout: 8)
        shot("echauffement-02-pause")
        // N'importe où dans la page : les conseils reprennent, le titre remet en pause ; glisser vers la gauche change de page
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
        wait(for: [etat("Pause")], timeout: 8)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        wait(for: [etat("Reprendre")], timeout: 8)
        app.buttons["echauffement-fait"].tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 5))
        XCTAssertFalse(texte("Échauffement").exists, "L'échauffement est terminé")
        XCTAssertTrue(texte("Développé incliné").exists, "Après l'échauffement vient la première vraie série")
        shot("echauffement-03-premiere-serie")
    }

    /// Étape de Force : montée progressive ; la charge changée coach réduit change aussi les charges d'approche
    func testChargesDApprocheSuiventLaCharge() {
        lancer()
        let ligne = texte("Développé incliné haltères : 10 rép.")
        XCTAssertTrue(ligne.waitForExistence(timeout: 5))
        let avant = ligne.label
        shot("echauffement-04-force")
        app.buttons["fermer-coach"].tap()
        ouvrirEtape(0)
        noterCharge("50", "devInc")
        shot("echauffement-04b-saisie")
        XCTAssertEqual(app.buttons["charge-devInc"].value as? String, "50 kg")
        fermerEtape()
        app.buttons["mini-coach"].tap()
        XCTAssertTrue(ligne.waitForExistence(timeout: 6))
        XCTAssertNotEqual(ligne.label, avant)
        XCTAssertTrue(ligne.label.contains("20 kg") && ligne.label.contains("30 kg") && ligne.label.contains("40 kg"), ligne.label)
        shot("echauffement-05-charge-changee")
        // Coach réduit : la mini-barre monte aussi, comme le coach (elle descendait depuis 60 min)
        app.buttons["fermer-coach"].tap()
        XCTAssertTrue(app.buttons["mini-coach"].waitForExistence(timeout: 6))
        XCTAssertFalse(texte("59:").exists)
        shot("echauffement-06-mini-barre")
    }
}
