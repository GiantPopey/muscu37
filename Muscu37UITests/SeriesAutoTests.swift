import XCTest

/// 2.11 : séries automatiques en 3/7 (étalonnage, décompte, série minutée, pause, arrêt, interrupteur, réglage)
final class SeriesAutoTests: RobotTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-auto37", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
    }

    /// Étape 2 de Haut 1 : superset 3/7
    private func ouvrirEtape37() {
        lancerEtape(1)
    }

    func testSeriesAutomatiques() {
        ouvrirEtape37()
        // Exercice jamais chronométré : étalonnage proposé, rien ne tourne, pas encore de « Fait »
        let passer = app.buttons["etalonnage-passer"]
        XCTAssertTrue(passer.waitForExistence(timeout: 8), "Série d'étalonnage proposée")
        XCTAssertTrue(app.buttons["etalonnage-demarrer"].exists)
        XCTAssertFalse(app.buttons["fait"].exists, "Rien ne tourne avant « Démarrer » ou « Passer »")
        XCTAssertTrue(app.switches["auto-coach"].exists)
        shot("auto-01-etalonnage")

        // « Passer » : décompte de 3 s, puis la série minutée
        passer.tap()
        let decompte = app.descendants(matching: .any)["decompte-depart"].firstMatch
        XCTAssertTrue(decompte.waitForExistence(timeout: 8), "Décompte avant la série")
        shot("auto-02-decompte")
        decompte.tap()
        let reps = app.staticTexts["repetitions"]
        XCTAssertTrue(reps.waitForExistence(timeout: 8), "Série automatique : répétitions affichées")
        XCTAssertTrue(reps.label.hasPrefix("Encore") || reps.label == "Dernière !", "Compte à rebours : \(reps.label)")
        XCTAssertTrue(app.buttons["serie-finie"].exists)
        XCTAssertTrue(app.buttons["je-n-y-arrive-plus"].exists)
        shot("auto-03-serie")

        // « Série finie », puis le tempo se corrige pendant le repos (série assez longue pour un tempo au-dessus du minimum)
        sleep(5)
        app.buttons["serie-finie"].tap()
        let lent = app.buttons["rythme-lent"]
        XCTAssertTrue(lent.waitForExistence(timeout: 8), "Tempo à corriger à chaque repos")
        let avant = lent.value as? String
        lent.tap()
        XCTAssertNotEqual(lent.value as? String, avant)
        XCTAssertFalse(app.staticTexts["rythme"].exists, "Aucun détail du tempo pendant la séance")
        XCTAssertFalse(app.buttons["annuler"].exists, "Ni « Réduire » ni « Pause » en bouton : le chrono se touche")
        shot("auto-03b-tempo-au-repos")
        app.buttons["passer"].tap()
        XCTAssertTrue(reps.waitForExistence(timeout: 8), "Série suivante automatique")

        // Toucher l'animation : pause ; « Reprendre la série » relance (après le décompte), « Série finie » reste possible
        app.descendants(matching: .any)["animation-serie"].firstMatch.tap()
        let reprendre = app.buttons["reprendre-serie"]
        XCTAssertTrue(reprendre.waitForExistence(timeout: 8), "Pause : le bouton rouge reprend la série")
        XCTAssertTrue(app.buttons["serie-finie"].exists, "Finir la série reste possible en pause")
        shot("auto-04-pause")
        reprendre.tap()
        XCTAssertTrue(decompte.waitForExistence(timeout: 8), "Reprise : décompte de 3 s")
        decompte.tap()
        XCTAssertFalse(reprendre.waitForExistence(timeout: 1))

        // Charge écrite en pleine série, clavier ouvert : la saisie tient, puis la série repart d'elle-même
        app.buttons["charge-poulPecs"].tap()
        let champ = app.alerts.textFields.firstMatch
        XCTAssertTrue(champ.waitForExistence(timeout: 8))
        sleep(1)
        XCTAssertTrue(champ.exists, "Le clavier ne referme pas la saisie")
        champ.typeText("12,5")
        app.alerts.buttons["OK"].tap()
        XCTAssertTrue(decompte.waitForExistence(timeout: 8), "La série repart après la saisie")
        decompte.tap()
        XCTAssertTrue((app.buttons["charge-poulPecs"].value as? String)?.contains("12,5") == true, "Charge enregistrée")

        // « Je n'y arrive plus » : confirmation, puis on reprend
        app.buttons["je-n-y-arrive-plus"].tap()
        let arreter = app.alerts.buttons["Arrêter l'étape"]
        XCTAssertTrue(arreter.waitForExistence(timeout: 8), "Confirmation avant d'arrêter l'étape")
        shot("auto-05-arreter")
        app.alerts.buttons["Reprendre la série"].firstMatch.tap()
        XCTAssertTrue(arreter.waitForNonExistence(timeout: 8), "L'alerte est fermée avant de toucher « Auto »")
        // La série était en pause pendant l'alerte : elle reprend après le décompte de 3 s (touché pour partir tout de suite)
        let reprise = app.staticTexts["decompte-depart"].firstMatch
        XCTAssertTrue(reprise.waitForExistence(timeout: 8), "« Reprendre la série » relance par le décompte")
        reprise.tap()

        // Couper « Auto » : retour au « Fait » habituel
        let sw = app.switches["auto-coach"]
        sw.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 8), "Auto coupé : « Fait » à chaque série")
        XCTAssertFalse(app.buttons["serie-finie"].exists)
        shot("auto-06-manuel")
    }

    /// Profil › Pendant la séance : l'option est la même que l'interrupteur du coach
    func testReglageSeriesAuto() {
        ouvrirProfil("reglages-pendant")
        let opt = app.switches["reglage-auto37"]
        XCTAssertTrue(opt.waitForExistence(timeout: 5))
        XCTAssertEqual(opt.value as? String, "1", "Activée par le coach ou ici : même option")
        shot("auto-07-reglage")

        // « − / + » puis « Réinitialiser le tempo appris » : Annuler ne change rien, Réinitialiser remet 4 s
        let tempo = { (v: String) in self.app.staticTexts[v].firstMatch }
        XCTAssertTrue(tempo("4 s").waitForExistence(timeout: 5))
        app.buttons["reglage-tempo-plus"].tap()
        XCTAssertTrue(tempo("4,5 s").waitForExistence(timeout: 5))
        let reset = app.buttons["reinitialiser-tempo"]
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        reset.tap()
        XCTAssertTrue(app.alerts.buttons["Annuler"].waitForExistence(timeout: 5))
        shot("auto-08-reinitialiser")
        app.alerts.buttons["Annuler"].tap()
        XCTAssertTrue(tempo("4,5 s").waitForExistence(timeout: 5), "Annuler ne change rien")
        reset.tap()
        app.alerts.buttons["Réinitialiser"].tap()
        XCTAssertTrue(tempo("4 s").waitForExistence(timeout: 5), "tout repart de 4 s")
        shot("auto-09-tempo-remis")
    }
}
