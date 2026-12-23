import XCTest

/// Parcours du vélo fractionné : lancement sans charge, minute forte, fin d'étape avec les champs du vélo
final class VeloTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-velo", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func texte(_ s: String) -> XCUIElement {
        app.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] %@", s)).firstMatch
    }

    func testVeloFractionne() {
        let demarrer = app.buttons["demarrer"]
        XCTAssertTrue(demarrer.waitForExistence(timeout: 8))
        shot("velo-01-aujourdhui")
        XCTAssertFalse(texte("Indique la charge").exists, "le vélo ne demande pas de charge")
        XCTAssertFalse(texte("Force 4").exists, "Pas de badge « Force » sur une séance sans étape de force")
        XCTAssertFalse(texte("Calories et résistance").exists, "Pas de consigne de saisie sur la ligne du vélo")
        XCTAssertTrue(texte("Cœur et poumons").exists, "Le vélo compte pour le cœur et les poumons")
        XCTAssertFalse(texte("Quadriceps").exists, "Plus de muscles des jambes pour le vélo")
        // Chaque étape dit ses muscles principaux avant le coach
        XCTAssertTrue(app.buttons["muscles-etape-0"].exists, "Ligne des muscles sous le titre de l'étape")

        // Le coach se lance directement sur l'échauffement, sans charge à renseigner
        demarrer.tap()
        let passer = app.buttons["passer"]
        XCTAssertTrue(passer.waitForExistence(timeout: 6))
        XCTAssertTrue(texte("Mise en route").exists, "Le début du vélo ne s'appelle plus « Échauffement »")
        XCTAssertTrue(texte("Fort 1/6").exists, "« Ensuite » annonce la première minute forte")
        XCTAssertEqual(app.staticTexts["compte-series"].label, "0/6 minutes fortes")
        shot("velo-02-echauffement")
        // Plus de 30 s de pédalage : 1 min. « Abandonner l'étape » propose de la garder ; « Annuler » continue le vélo
        sleep(32)
        app.buttons["terminer-coach"].tap()
        let abandonner = app.buttons["Abandonner l'étape"].firstMatch
        XCTAssertTrue(abandonner.waitForExistence(timeout: 5))
        abandonner.tap()
        XCTAssertTrue(app.alerts.buttons["Oui, garder mes 1 min"].waitForExistence(timeout: 5))
        shot("velo-02b-garder-minutes")
        app.alerts.buttons["Annuler"].tap()

        passer.tap()
        XCTAssertTrue(texte("Fort 1/6").waitForExistence(timeout: 4))
        sleep(1)
        shot("velo-03-minute-forte")
        // « Muscles travaillés » pendant le vélo : la fiche cœur et poumons, sans planche des jambes
        app.buttons["muscles-velo"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["cardio-coeur-poumons"].waitForExistence(timeout: 4))
        shot("velo-03b-coeur-poumons")
        app.buttons["Fermer"].tap()
        XCTAssertTrue(passer.waitForExistence(timeout: 4))

        passer.tap()
        XCTAssertTrue(texte("Facile 1/6").waitForExistence(timeout: 4))
        shot("velo-04-minute-facile")

        // Jusqu'au retour au calme : le bouton du bas devient « Terminer le vélo »
        for _ in 0..<11 { passer.tap() }
        XCTAssertTrue(texte("Retour au calme").waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["Terminer le vélo"].exists)
        shot("velo-05-retour-au-calme")

        // Fin du dernier minuteur : ressenti d'abord, chiffres du vélo repliés derrière une ligne, sans kg
        passer.tap()
        let chiffres = app.buttons["ajouter-chiffres"]
        XCTAssertTrue(chiffres.waitForExistence(timeout: 6))
        XCTAssertFalse(app.textFields["kcal"].exists, "Champs repliés par défaut")
        XCTAssertEqual(app.staticTexts["etape-finie"].label.uppercased(), "ÉTAPE 1 ARRÊTÉE")
        XCTAssertTrue(app.buttons["En partie"].firstMatch.isSelected, "Vélo écourté : « En partie », avec les minutes pédalées")
        XCTAssertEqual(app.textFields["minutes"].value as? String, "1")
        shot("velo-06a-fin-etape-repliee")
        app.buttons["Tout réussi"].firstMatch.tap()
        XCTAssertTrue(app.textFields["minutes"].waitForNonExistence(timeout: 3))
        // Collée au bouton « Continuer », la ligne peut perdre le toucher du robot : on la remonte d'abord
        app.swipeUp()
        chiffres.tap()
        let kcal = app.textFields["kcal"]
        XCTAssertTrue(kcal.waitForExistence(timeout: 4))
        XCTAssertTrue(app.textFields["resistance-facile"].exists)
        XCTAssertTrue(app.textFields["km"].exists)
        XCTAssertFalse(texte(" kg").exists)
        shot("velo-06-fin-etape")
        kcal.tap()
        kcal.typeText("250")
        app.buttons["continuer-ressenti"].tap()
        sleep(2)
        XCTAssertTrue(texte("100 % fait").waitForExistence(timeout: 4), "Le vélo validé compte dans le pourcentage")
        XCTAssertTrue(app.staticTexts["Séance finie"].exists)
        shot("velo-07-apres")
        app.buttons["enregistrer-finie"].tap()
        XCTAssertTrue(app.staticTexts["seance-enregistree"].waitForExistence(timeout: 6), "Tout est fait : enregistrée sans question")
    }
}
