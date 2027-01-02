import XCTest

/// Essai guidé, du premier écran au dernier ; la fenêtre de la voix après une mise à jour ; une partie relancée depuis l'Aide
final class EssaiGuideTests: RobotTestCase {
    /// `deja` : l'essai de la 2.20 a déjà été proposé ; `voix` : nil laisse ce que l'appli a noté
    private func ouvrir(deja: Bool, voix: Bool?, _ plus: String...) {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-essai"] + plus + ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR", "-essaiPropose", deja ? "YES" : "NO"] + (voix.map { ["-voixProposee", $0 ? "YES" : "NO"] } ?? [])
        app.launch()
    }

    /// Nouvelle installation
    func testEssaiComplet() {
        ouvrir(deja: false, voix: false)
        toucher("essai-commencer", image: "essai-01-proposition")
        toucher("essai-liste", image: "essai-02-vue")
        toucher("essai-plein")
        toucher("essai-garder-vue")
        toucher("essai-fait", image: "essai-03-force")
        toucher("essai-passer-repos", image: "essai-04-repos")
        toucher("essai-fait")
        toucher("essai-voix-james", image: "essai-05-voix")
        toucher("essai-garder-voix", image: "essai-05-voix-james")
        app.alerts.buttons["Pas maintenant"].tap()
        toucher("essai-pause")
        toucher("essai-serie-finie", image: "essai-06-serie-pause")
        toucher("essai-lent")
        toucher("essai-passer-repos", image: "essai-07-tempo")
        toucher("essai-serie-finie")
        toucher("ressenti-essai-2", image: "essai-08-ressenti")
        toucher("essai-j-y-suis", image: "essai-09-suivante")
        XCTAssertTrue(app.buttons["fin-seance-continuer"].waitForExistence(timeout: 8))
        sleep(6)
        toucher("fin-seance-continuer", image: "essai-10-fin")
        toucher("essai-explorer", image: "essai-11-bilan")
        // Plein écran gardé : son bouton dit « Démarrer », pas « Reprendre » ; rien n'est en cours
        let b = app.buttons["plein-0"]
        XCTAssertTrue(b.waitForExistence(timeout: 8))
        XCTAssertEqual(b.label, "Démarrer")
        XCTAssertTrue(b.isHittable)
        XCTAssertTrue(app.buttons["vue-plein"].isSelected, "la vue choisie est gardée")
    }

    /// Mise à jour depuis la 2.20, avec ses séances : la fenêtre s'ouvre une fois, et mène à la voix puis au 3/7
    func testFenetreApresMiseAJour() {
        ouvrir(deja: true, voix: false, "-flamme-allumee")
        toucher("essai-fermer", image: "essai-12-nouveaute")
        XCTAssertTrue(app.buttons["essai-voix"].waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.buttons["demarrer"].isHittable)
        app.terminate()
        // Rouverte : plus rien
        ouvrir(deja: true, voix: nil, "-flamme-allumee")
        XCTAssertTrue(app.buttons["demarrer"].waitForExistence(timeout: 12))
        XCTAssertFalse(app.buttons["essai-voix"].waitForExistence(timeout: 5), "une seule fois")
        // Une partie, depuis l'Aide
        ouvrirProfil("reglages-aide")
        toucher("aide-essai")
        toucher("essai-partie-vue", image: "essai-13-parties")
        toucher("essai-garder-vue")
        toucher("essai-explorer")
        XCTAssertTrue(app.buttons["demarrer"].waitForExistence(timeout: 8))
        app.terminate()
        // « Essayer la voix »
        ouvrir(deja: true, voix: false, "-flamme-allumee")
        toucher("essai-voix")
        toucher("essai-garder-voix")
        app.alerts.buttons["Allumer"].tap()
        toucher("essai-serie-finie")
        toucher("essai-passer-repos")
        toucher("essai-serie-finie")
        toucher("essai-explorer")
        XCTAssertTrue(app.buttons["demarrer"].waitForExistence(timeout: 8))
    }

    private func toucher(_ id: String, image: String? = nil, file: StaticString = #filePath, line: UInt = #line) {
        let b = app.buttons[id].firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 12), "« \(id) » absent", file: file, line: line)
        if let image { sleep(1); shot(image) }
        b.tap()
    }
}
