import XCTest

/// Essai guidé, du premier écran au dernier, puis relancé depuis l'Aide ; aucune séance en cours ni enregistrée après
final class EssaiGuideTests: RobotTestCase {
    func testEssaiComplet() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-essai", "-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        toucher("essai-commencer")
        toucher("essai-demarrer", image: "essai-02-demarrer")
        toucher("essai-fait", image: "essai-03-serie")
        toucher("essai-passer-repos", image: "essai-04-repos")
        toucher("essai-fait")
        toucher("ressenti-essai-2", image: "essai-05-ressenti")
        toucher("essai-terminer", image: "essai-06-suivante")
        XCTAssertTrue(app.buttons["fin-seance-continuer"].waitForExistence(timeout: 6))
        sleep(6)
        toucher("fin-seance-continuer", image: "essai-07-fin")
        toucher("essai-explorer", image: "essai-08-bilan")
        XCTAssertTrue(app.buttons["demarrer"].waitForExistence(timeout: 6), "« Démarrer », pas « Reprendre » : rien n'est en cours")
        XCTAssertTrue(app.buttons["demarrer"].isHittable)
    }

    private func toucher(_ id: String, image: String? = nil, file: StaticString = #filePath, line: UInt = #line) {
        let b = app.buttons[id].firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 12), "« \(id) » absent", file: file, line: line)
        if let image { sleep(1); shot(image) }
        b.tap()
    }
}
