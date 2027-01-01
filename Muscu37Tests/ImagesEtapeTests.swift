import SwiftUI
import XCTest
@testable import Muscu37

/// 2.15 : fin d'étape en une touche, étape suivante, charge changée sur place, réglages courts (même classe : images dans chaque langue)
extension ImagesTests {
    /// Séries finies de l'étape 2 de Haut 1 : toutes celles des exercices gardés
    private func etape2(_ gardes: [String]) -> FeelTarget {
        let b = P.day("lun").blocks("A")[1], debut = Date().addingTimeInterval(-1800)
        var d = Draft()
        d.started = debut
        d.times = P.steps(b, fmt: "37").enumerated().filter { $1.work && gardes.contains($1.ex) }.map { i, st in
            TimeMark(b: 1, x: st.ex, l: st.label, w: true, warm: false, s: debut.addingTimeInterval(Double(i) * 40), e: debut.addingTimeInterval(Double(i) * 40 + 30), i: i)
        }
        s.setDraft(d, "lun", "A")
        return FeelTarget(day: "lun", week: "A", block: 1)
    }

    func testUneToucheParExercice() throws {
        let ex = P.day("lun").blocks("A")[1].ex
        var xp: Int?
        let x = try ecran(StepFeelSheet(target: etape2(ex)) { xp = $0 })
        XCTAssertEqual(x.element("resultat-etape-\(ex[0])")?.accessibilityLabel, L("Toutes les séries faites"))
        verifier(x, "ressenti-etape")
        x.toucher("ressenti-\(ex[0])-1")
        x.attendre(1)
        XCTAssertNil(xp, "Il manque la réponse du deuxième exercice")
        x.toucher("ressenti-\(ex[1])-3")
        x.jusqua("la suite s'ouvre sans « Continuer »") { xp != nil }
        let r = s.draft("lun", "A").res
        XCTAssertEqual(r[ex[0] + "|37"]?.feel, 1)
        XCTAssertEqual(r[ex[1] + "|37"]?.feel, 3)
        XCTAssertEqual(r[ex[1] + "|37"]?.state, "ok")
    }

    /// Étape cochée depuis son numéro : tout réussi d'office, durée prévue pour le vélo, sans XP
    func testCocheeALaMain() throws {
        let b = P.day("lun").blocks("A"), velo = try XCTUnwrap(b.firstIndex { $0.kind == .cardio })
        var xp: Int?
        let x = try ecran(StepFeelSheet(target: FeelTarget(day: "lun", week: "A", block: 1), aLaMain: true) { xp = $0 })
        for e in b[1].ex { x.toucher("ressenti-\(e)-2") }
        x.jusqua("elle est enregistrée") { xp != nil }
        XCTAssertEqual(xp, 0)
        for e in b[1].ex { XCTAssertEqual(s.draft("lun", "A").res[e + "|37"], ExRes(state: "ok", feel: 2)) }
        XCTAssertNotNil(s.draft("lun", "A").started, "la séance est commencée")
        x.fermer()
        let y = try ecran(StepFeelSheet(target: FeelTarget(day: "lun", week: "A", block: velo), aLaMain: true) { _ in })
        y.toucher("continuer-ressenti")
        XCTAssertEqual(s.draft("lun", "A").res["velo|cardio"]?.mins, Int(P.minutes(b[velo])))
    }

    /// « Corriger », même touché juste après le dernier ressenti, arrête l'avance automatique : le résultat choisi est gardé
    func testCorrigerArreteLAvance() throws {
        let ex = P.day("lun").blocks("A")[1].ex
        var fini = false
        let x = try ecran(StepFeelSheet(target: etape2(ex)) { _ in fini = true })
        x.toucher("ressenti-\(ex[0])-1")
        x.toucher("ressenti-\(ex[1])-3")
        x.toucher("corriger-\(ex[1])")
        x.attendre(1.2)
        XCTAssertFalse(fini, "Le résultat n'est pas encore corrigé")
        func choix(_ v: UIView) -> UISegmentedControl? { v as? UISegmentedControl ?? v.subviews.lazy.compactMap(choix).first }
        let c = try XCTUnwrap(choix(x.fenetre))
        c.selectedSegmentIndex = 1
        c.sendActions(for: .valueChanged)
        x.attendre(1.2)
        XCTAssertFalse(fini)
        x.toucher("continuer-ressenti")
        XCTAssertTrue(fini)
        let r = s.draft("lun", "A").res[ex[1] + "|37"]
        XCTAssertEqual(r?.state, "part")
        XCTAssertEqual(r?.feel, 3)
    }

    /// « Sans XP » reste affiché, et « Passer » enregistre sans réponse
    func testEtapeTropViteEtPasser() throws {
        let ex = P.day("lun").blocks("A")[1].ex, cible = etape2([ex[0]])
        var d = s.draft("lun", "A")
        d.times = d.times.prefix(1).map { var m = $0; m.e = m.s.addingTimeInterval(1); return m }
        s.setDraft(d, "lun", "A")
        var fini = false
        let x = try ecran(StepFeelSheet(target: cible) { _ in fini = true })
        XCTAssertTrue(x.contient(L("Finie trop vite pour compter")))
        XCTAssertEqual(x.element("resultat-etape-\(ex[0])")?.accessibilityLabel, L("En partie"))
        XCTAssertEqual(x.element("resultat-etape-\(ex[1])")?.accessibilityLabel, L("Non fait"))
        x.toucher("continuer-ressenti")
        XCTAssertTrue(fini)
        XCTAssertNil(s.draft("lun", "A").res[ex[0] + "|37"]?.feel)
    }

    func testEtapeSuivante() throws {
        let day = P.day("lun"), ex = ["poulPecs", "curlBarre"]
        var choix: Int?, lance: Int?
        ExerciseAnimation.figee = true
        addTeardownBlock { @MainActor in ExerciseAnimation.figee = false }
        let x = try ecran(EtapeSuivanteView(day: day, week: "A", block: 1, autres: [2, 3], choisir: { choix = $0 }, fini: { lance = $0 }))
        verifier(x, "etape-suivante", masques: [CGRect(x: 110, y: 60, width: 170, height: 50)])   // chrono de la séance
        XCTAssertTrue(x.contient(L("1 · En premier")))
        x.toucher("charge-plus-\(ex[0])")
        XCTAssertEqual(s.draft("lun", "A").kg[ex[0] + "|37"], 7.5 + P.step(ex[0]))
        x.toucher("charge-moins-\(ex[0])")
        XCTAssertEqual(s.draft("lun", "A").kg[ex[0] + "|37"], 7.5)
        x.toucher("demarrer-suivante")
        XCTAssertEqual(lance, 1)
        XCTAssertNil(choix)
        x.fermer()
        // Face pull : aucune charge connue, on ne part pas sans elle
        lance = nil
        let y = try ecran(EtapeSuivanteView(day: day, week: "A", block: 4, autres: [], choisir: { _ in }, fini: { lance = $0 }))
        y.attendre(1)   // le doigt du ressenti est ignoré à l'ouverture
        y.toucher("demarrer-suivante")
        XCTAssertNil(lance)
        XCTAssertTrue(y.contient(String(localized: "Indique la charge pour \(P.name("facePull"))")))
        y.jusqua("le clavier s'ouvre") { y.alerte?.textFields?.count == 1 }
        y.choisir(L("Annuler"))
        y.toucher("charge-plus-facePull")
        y.toucher("demarrer-suivante")
        XCTAssertEqual(lance, 4)
        y.fermer()
        // Exercice seul : une carte large, le même décompte
        let bas = P.day("mar"), seul = try XCTUnwrap(bas.blocks("A").firstIndex { $0.ex.count == 1 && $0.kind != .cardio })
        verifier(try ecran(EtapeSuivanteView(day: bas, week: "A", block: seul, autres: [], choisir: { _ in }, fini: { _ in })), "etape-suivante-seul",
                 masques: [CGRect(x: 110, y: 60, width: 170, height: 50)])
    }

    /// Ordre : les étapes d'après, puis celles laissées avant ; plus rien quand tout est fait
    func testOrdreDesEtapesRestantes() {
        let day = P.day("lun"), n = day.blocks("A").count
        func faire(_ i: Int) {
            var d = s.draft("lun", "A")
            let b = day.blocks("A")[i]
            for x in b.ex { d.res[x + "|" + P.fmt(b, upper: day.upper, week: "A")] = ExRes(state: "ok") }
            s.setDraft(d, "lun", "A")
        }
        faire(2)
        XCTAssertEqual(s.etapesRestantes(day, "A", apres: 2), Array(3..<n) + [0, 1])
        (0..<n).forEach(faire)
        XCTAssertEqual(s.etapesRestantes(day, "A", apres: n - 1), [])
    }

    /// Dans le coach : « + » change la charge de la séance ; la saisie accepte la virgule et refuse l'impossible
    func testChargeDansLeCoach() throws {
        e.start(day: "lun", week: "A", block: 0, warm: false)
        e.minimized = true
        let x = try ecran(CoachView()), ex = try XCTUnwrap(e.step?.ex)
        let avant = try XCTUnwrap(s.startKg(ex, "4×5"))
        x.toucher("charge-plus-\(ex)")
        XCTAssertEqual(s.draft("lun", "A").kg[ex + "|4×5"], avant + P.step(ex))
        x.toucher("charge-\(ex)")
        x.jusqua("la saisie s'ouvre") { x.alerte?.textFields?.count == 1 }
        let champ = try XCTUnwrap(x.alerte?.textFields?.first)
        champ.text = "22,5"
        champ.sendActions(for: .editingChanged)
        x.choisir("OK")
        XCTAssertEqual(s.draft("lun", "A").kg[ex + "|4×5"], 22.5)
        XCTAssertEqual(ChargeCapsule.nombre("22,5"), 22.5)
        XCTAssertEqual(ChargeCapsule.nombre("22.5"), 22.5)
        XCTAssertNil(ChargeCapsule.nombre(""))
        XCTAssertNil(ChargeCapsule.nombre("9000"))
    }

    /// Série automatique : elle attend pendant la saisie de la charge, puis repart après 3 s
    func testSaisieArreteLaSerieAuto() throws {
        UserDefaults.standard.set(true, forKey: "auto37")
        e.start(day: "lun", week: "A", block: 1, warm: false)
        e.startAuto()
        e.minimized = true
        let x = try ecran(CoachView()), ex = try XCTUnwrap(e.step?.ex)
        XCTAssertNil(e.paused)
        x.toucher("charge-\(ex)")
        x.jusqua("la saisie s'ouvre") { x.alerte != nil }
        XCTAssertNotNil(e.paused, "La série continuerait derrière la saisie")
        x.choisir(L("Annuler"))
        x.jusqua("la série repart") { self.e.leadIn != nil || self.e.paused == nil }
    }

    /// Repos d'une étape 3/7 : « Plus lent » et « Plus vite » même quand le tempo est déjà appris
    func testTempoAuRepos() throws {
        UserDefaults.standard.set(true, forKey: "auto37")
        let ex = P.day("lun").blocks("A")[1].ex
        Tempo.remplacer(Dictionary(uniqueKeysWithValues: ex.map { ($0, [3.4]) }))
        e.start(day: "lun", week: "A", block: 1, warm: false)
        e.minimized = true
        while e.step?.work == true { e.startAuto(); e.advance(seule: true) }
        e.togglePause()
        let x = try ecran(CoachView()), fini = try XCTUnwrap(e.tempoAuRepos)
        verifier(x, "tempo-au-repos")
        x.toucher("rythme-vite")
        XCTAssertEqual(Tempo.secondes(fini), 3.4 * 0.87, accuracy: 0.001)
        x.toucher("rythme-lent")
        x.toucher("rythme-lent")
        XCTAssertEqual(Tempo.secondes(fini), 3.4 * 0.87 * 1.15 * 1.15, accuracy: 0.001)
    }

    func testReglagesCourts() throws {
        let x = try ecran(NavigationStack { SettingsPage() })
        for id in ["reglages-seances", "reglages-pendant", "reglages-rappels", "absences", "reglages-apparence", "reglages-aide"] {
            XCTAssertNotNil(x.element(id), id)
        }
        // Le numéro de compilation change à chaque envoi
        verifier(x, "reglages", masques: [CGRect(x: 0, y: 640, width: 393, height: 212)])
    }
}
