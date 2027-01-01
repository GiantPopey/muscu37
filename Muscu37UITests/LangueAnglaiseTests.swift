import XCTest

/// App en anglais : parcourt les écrans principaux et relève tout texte affiché qui serait resté en français.
final class LangueAnglaiseTests: RobotTestCase {
    private var trouves: [String: Set<String>] = [:]

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uitest", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
    }

    /// Accents français ou petits mots qui n'existent pas en anglais
    private let francais = try! NSRegularExpression(
        pattern: "[éèêàâùûôîïçœ]|\\b(le|les|des|du|une|et|pour|avec|sans|séance|série|repos|semaine|jour|aujourd|fait|étape|toucher|réglages|rangs|progrès|profil|annuler|terminer|enregistrer|passer|ajouter|supprimer|modifier)\\b",
        options: [.caseInsensitive])
    /// Mots identiques dans les deux langues, ou noms propres
    private let permis: Set<String> = ["Muscu 3/7", "MUSCU 3/7"]

    /// Une seule lecture de l'écran (arbre d'accessibilité en texte) : bien plus rapide que d'interroger chaque élément
    private let libelle = try! NSRegularExpression(pattern: "(?:label|value|title): '((?:[^'\\\\]|\\\\.)*)'")
    private func releve(_ ecran: String) {
        let arbre = app.debugDescription
        for m in libelle.matches(in: arbre, range: NSRange(arbre.startIndex..., in: arbre)) {
            guard let r = Range(m.range(at: 1), in: arbre) else { continue }
            let t = String(arbre[r])
            if t.isEmpty || permis.contains(t) { continue }
            if francais.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil { trouves[ecran, default: []].insert(t) }
        }
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = "en-" + ecran
        a.lifetime = .keepAlways
        add(a)
    }

    private func defile(_ ecran: String, fois: Int = 4) {
        releve(ecran)
        for i in 0..<fois { app.swipeUp(velocity: .fast); releve("\(ecran)-\(i + 1)") }
        for _ in 0..<fois { app.swipeDown(velocity: .fast) }
    }
    /// Dans une fenêtre, sans remonter : tirée vers le bas depuis le haut, elle se fermerait
    private func haut(_ ecran: String) { releve(ecran); app.swipeUp(); releve(ecran + "-1") }

    private func fermerFeuille() {
        if app.buttons["Done"].exists { app.buttons["Done"].tap() }
        else if app.buttons["Close"].exists { app.buttons["Close"].firstMatch.tap() }
        else { app.swipeDown(velocity: .fast) }
    }

    func testAucunTexteFrancaisEnAnglais() {
        // Aujourd'hui
        XCTAssertTrue(app.buttons["demarrer"].waitForExistence(timeout: 8))
        defile("aujourdhui")
        if app.buttons["aide"].exists { app.buttons["aide"].tap(); sleep(1); releve("aide"); fermerFeuille() }
        if app.buttons["muscles-du-jour"].exists { app.buttons["muscles-du-jour"].tap(); sleep(1); releve("muscles"); fermerFeuille() }

        // Coach : série, repos, pause, feuille de série
        app.buttons["demarrer"].tap()
        XCTAssertTrue(app.buttons["fait"].waitForExistence(timeout: 6))
        releve("coach-serie")
        app.buttons["fait"].tap()
        if app.buttons["pause"].waitForExistence(timeout: 5) {
            releve("coach-repos")
            app.buttons["pause"].tap()
            releve("coach-pause")
            app.buttons["pause"].tap()
        }
        if app.buttons["fermer-coach"].exists { app.buttons["fermer-coach"].tap() }
        _ = app.buttons["mini-coach"].waitForExistence(timeout: 5)
        releve("mini-coach")

        // Page d'une étape, puis résultat d'un exercice
        ouvrirEtape(0)
        releve("etape")
        let rond = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'resultat-'")).firstMatch
        if rond.waitForExistence(timeout: 8) {
            rond.tap(); sleep(1); releve("resultat")
            if app.buttons["option-part"].exists { app.buttons["option-part"].tap(); releve("resultat-partiel") }
            // Formulaire modifié : « Annuler » demande d'abord
            app.buttons["Cancel"].firstMatch.tap()
            if app.alerts.buttons["Leave"].waitForExistence(timeout: 5) { releve("quitter"); app.alerts.buttons["Leave"].tap() }
        }
        if etapeDepliee != nil { fermerEtape() }
        app.swipeDown(velocity: .fast)
        app.buttons["vue-plein"].tap(); sleep(1); releve("plein-ecran")
        app.buttons["vue-liste"].tap()

        // Profil et réglages
        ouvrirProfil()
        haut("profil")
        // Chaque page des réglages est ouverte pour de vrai : une ligne absente est un échec
        for (id, sous) in [("reglages-pendant", ["reglages-son", "tempo-exercice"]), ("reglages-rappels", ["reglages-motivation"]), ("absences", []), ("reglages-sante", []),
                           ("reglages-donnees", ["sauvegarde-auto", "sauvegarde-restaurer"]), ("reglages-apparence", []), ("reglages-aide", [])] {
            scrollTo(app.buttons[id], max: 4)
            guard app.buttons[id].exists else { XCTFail("Ligne « \(id) » absente du Profil"); continue }
            app.buttons[id].tap(); sleep(1)
            haut(id)
            for s in sous {
                let b = app.buttons[s]
                XCTAssertTrue(b.waitForExistence(timeout: 8), s)
                b.tap(); sleep(1)
                haut(s)
                retour(); sleep(1)
            }
            retour(); sleep(1)
        }
        fermerFeuille()

        // Rangs puis Progrès (onglets 2 et 3)
        app.tabBars.buttons.element(boundBy: 1).tap(); sleep(1)
        defile("rangs", fois: 2)
        app.tabBars.buttons.element(boundBy: 2).tap(); sleep(1)
        defile("progres", fois: 4)
        for vue in ["Day", "Week", "Month", "Year"] {
            XCTAssertTrue(app.buttons[vue].exists, vue)
            app.buttons[vue].tap(); releve("calendrier-" + vue)
        }
        for page in ["charges", "series", "cardio", "poids", "repas", "seances"] {
            scrollTo(app.buttons["progres-" + page])
            app.buttons["progres-" + page].tap(); sleep(1)
            releve("progres-" + page)
            app.navigationBars.buttons.element(boundBy: 0).tap(); sleep(1)
        }

        let rapport = trouves.keys.sorted().map { "\($0) : " + trouves[$0]!.sorted().joined(separator: " | ") }
        print("TEXTE FRANCAIS EN ANGLAIS\n" + rapport.joined(separator: "\n"))
        XCTAssertTrue(trouves.isEmpty, "Texte resté en français :\n" + rapport.joined(separator: "\n"))
    }
}
