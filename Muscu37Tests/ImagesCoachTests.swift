import SwiftUI
import XCTest
@testable import Muscu37

/// 2.20 : le coach page par page, sur un iPhone normal, un petit et avec de grands textes (même classe : images dans chaque langue)
extension ImagesTests {
    /// Coach ouvert, horloge de la séance à 0:00, dessins immobiles
    private func coach(_ bloc: Int, jour: String = "lun", at: Int = 0, auto: Bool = false) {
        var d = Draft()
        d.started = Date().addingTimeInterval(3600)
        s.data.drafts[Store.today() + jour + "A"] = d
        UserDefaults.standard.set(auto, forKey: "auto37")
        e.start(day: jour, week: "A", block: bloc, at: at, warm: false)
        e.minimized = true
        ExerciseAnimation.figee = true
        addTeardownBlock { @MainActor in ExerciseAnimation.figee = false }
    }
    /// Série automatique lente : le compte ne change pas pendant la photo
    private func lente() {
        let ex = ["lun", "mar"].flatMap { P.day($0).blocks("A") }.flatMap(\.ex)
        Tempo.remplacer(Dictionary(ex.map { ($0, [10]) }, uniquingKeysWith: { a, _ in a }))
        addTeardownBlock { @MainActor in Tempo.reinitialiser() }
    }

    func testCoachSerieSansCompte() throws {
        coach(0)
        let x = try fige(CoachView())
        verifier(x, "coach-serie")
        x.toucher("animation-serie")
        x.jusqua("le dessin ouvre les muscles") { x.element("fermer") != nil }
        XCTAssertFalse(e.isPaused)
    }

    /// Coach lancé sans charge (bouton de l'écran verrouillé seulement) : la capsule est cerclée de rouge, sans consigne
    func testCoachChargeAIndiquer() throws {
        coach(4)
        XCTAssertNil(e.step.flatMap { e.charge($0) })
        verifier(try fige(CoachView()), "coach-charge-vide")
    }

    /// « Reprendre » avec un Face pull sans charge : rien ne part, la charge est demandée ; écrite, le coach reprend. Avec ou sans place gardée
    func testReprendreDemandeLaCharge() throws {
        for place in [true, false] {
            if e.active { e.quit() }
            var d = Draft()
            d.started = Date(); d.touche = Date()
            let blocs = P.day("lun").blocks("A")
            for b in blocs.prefix(4) { for x in b.ex { d.res[x + "|" + P.fmt(b, upper: true, week: "A")] = ExRes(state: "ok") } }
            s.data.drafts[Store.today() + "lunA"] = d
            s.data.coach = place ? CoachSave(date: Store.today(), day: "lun", week: "A", block: 4, at: 0) : nil
            let ui = UIState(), x = try fige(TodayView(), ui: ui)
            x.toucher("reprendre")
            XCTAssertFalse(e.active, "pas de coach sans charge (place gardée : \(place))")
            XCTAssertEqual(ui.missingKg.count, 1)
            s.charge("facePull", P.fmt(blocs[4], upper: true, week: "A"), "lun", "A").wrappedValue = 12
            x.toucher("reprendre")
            XCTAssertTrue(e.active)
            XCTAssertEqual(e.blockIndex, 4)
            x.fermer()
        }
    }

    /// Pause sur un petit iPhone : le rond rétrécit avec la page
    func testPauseSurPetitIPhone() throws {
        func petit(_ nom: String) throws { verifier(try fige(CoachView(etroit: false).frame(width: 375), hauteur: 667), nom) }
        lente()
        coach(1, auto: true)
        e.startAuto()
        e.leadIn = nil
        e.togglePause()
        try petit("coach-auto-pause-petit")
        UserDefaults.standard.set(false, forKey: "auto37")
        e.start(day: "lun", week: "A", block: 0, warm: true)
        e.minimized = true
        e.togglePause()
        e.paused = e.restTotal - 222
        try petit("echauffement-pause-petit")
        coach(5, jour: "jeu", at: 5)
        e.togglePause()
        e.paused = 42
        try petit("coach-velo-fort-petit")
    }

    func testCoachSerieAutomatique() throws {
        lente()
        coach(1, auto: true)
        e.startAuto()
        e.leadIn = nil
        let x = try fige(CoachView())
        verifier(x, "coach-auto")
        XCTAssertEqual(x.element("repetitions")?.accessibilityLabel, String(localized: "Encore \(3)"), "comme la voix")
        x.toucher("animation-serie")
        XCTAssertTrue(e.isPaused)
        verifier(x, "coach-auto-pause")
        XCTAssertNotNil(x.element("serie-finie"), "finir reste possible")
        x.toucher("reprendre-serie")
        XCTAssertNotNil(e.leadIn)
        x.jusqua("la série repart") { !self.e.isPaused }
        x.toucher("animation-serie")
        x.toucher("animation-serie")
        XCTAssertNotNil(e.leadIn, "retoucher reprend")
        x.jusqua("la série repart encore") { !self.e.isPaused }
        // Dernière répétition
        e.end = Date().addingTimeInterval(8)
        x.jusqua("dernière") { x.element("repetitions")?.accessibilityLabel == L("Dernière !") }
        x.toucher("animation-serie")
        x.toucher("serie-finie")
        XCTAssertTrue(e.isRest)
        XCTAssertFalse(e.isPaused)
    }

    /// Petit iPhone et très grands textes : rien ne déborde
    func testCoachPetitEcranEtGrandsTextes() throws {
        lente()
        coach(2, jour: "mar", auto: true)   // un côté à la fois : le nom, le côté et la charge
        e.startAuto()
        e.leadIn = nil
        verifier(try fige(CoachView(etroit: true).frame(width: 320), hauteur: 667), "coach-auto-petit")
        e.togglePause()
        e.paused = e.restTotal   // un Mac lent a déjà compté
        verifier(try fige(CoachView().environment(\.dynamicTypeSize, .accessibility3)), "coach-auto-grand-texte")
        coach(0, at: 1)
        e.togglePause()
        verifier(try fige(CoachView(etroit: true).frame(width: 320).environment(\.dynamicTypeSize, .accessibility3), hauteur: 667), "coach-repos-petit-grand-texte")
    }

    func testCoachDecomptes() throws {
        lente()
        coach(2, jour: "mar", auto: true)
        e.leadIn = Date().addingTimeInterval(60)
        verifier(try fige(CoachView()), "coach-decompte")
        e.changement = true
        e.steps[0].cote = .droite
        verifier(try fige(CoachView()), "coach-change-cote")
    }

    func testCoachEtalonnage() throws {
        Tempo.reinitialiser()
        coach(1, auto: true)
        XCTAssertTrue(e.calibWait)
        let x = try fige(CoachView())
        verifier(x, "coach-etalonnage")
        x.toucher("etalonnage-demarrer")
        XCTAssertTrue(e.calibrating)
    }

    func testCoachVelo() throws {
        coach(5)
        e.togglePause()
        e.paused = 750
        let x = try fige(CoachView())
        verifier(x, "coach-velo")
        x.toucher("muscles-velo")
        x.jusqua("cœur et poumons") { x.element("cardio-coeur-poumons") != nil }
        x.fermer()
        coach(5, jour: "jeu", at: 5)
        XCTAssertTrue(e.hot)
        e.togglePause()
        e.paused = 42
        verifier(try fige(CoachView()), "coach-velo-fort")
    }

    /// Fiche d'une série, muscles de l'exercice et coach réduit
    func testFicheMusclesEtMiniBarre() throws {
        coach(1)
        verifier(try fige(SeriesSheet(index: 0), hauteur: 300), "fiche-serie")
        verifier(try fige(MuscleSheet(ex: "poulPecs")), "muscles-exercice")
        e.advance()
        e.togglePause()
        e.paused = 12
        verifier(try fige(ZStack { T.bg; MiniCoachBar().padding(12) }, hauteur: 240), "mini-coach")
    }

    /// « Machine prise ? » : une vraie liste ; une étape touchée est choisie, l'accueil reste possible
    func testMachinePrise() throws {
        var choix: Int?, accueil = false
        let x = try fige(MachinePrise(day: P.day("lun"), week: "A", autres: [2, 3, 4, 5], choisir: { choix = $0 }, accueil: { accueil = true }), hauteur: 565)
        verifier(x, "machine-prise")
        x.toucher("autre-etape-3")
        XCTAssertEqual(choix, 3)
        x.toucher("autre-accueil")
        XCTAssertTrue(accueil)
    }

    func testBandeaux() throws {
        let b = [Banner.step(1, xp: 40, reason: nil), Banner.step(1, xp: 70, reason: nil, records: [P.name("curlBarre") + " · " + nf(22.5) + " kg"]),
                 Banner(title: String(localized: "Étape \(2) gardée en partie"), detail: L("La séance continue"), earned: false, icone: "minus"),
                 Banner.step(1, xp: 0, reason: L("étape faite trop vite"))]
        verifier(try fige(VStack(spacing: 24) { ForEach(b) { BannerView(banner: $0) } }.frame(maxWidth: .infinity, maxHeight: .infinity).background(T.accent), hauteur: 520), "bandeaux")
    }

    func testRessentiDuVelo() throws {
        let velo = 5
        var avant = Entry(ex: "velo", fmt: "cardio", kg: 0, ok: true)
        avant.kcal = 94; avant.resist = [6]; avant.km = 8.2
        s.data.logs = [LogItem(id: "v", date: D.string(Date().addingTimeInterval(-3 * 86_400)), day: "lun", week: "A",
                               entries: [avant])]
        var d = Draft()
        d.started = Date().addingTimeInterval(-1300)
        d.times = [TimeMark(b: velo, x: "velo", l: "", w: false, warm: false, s: Date().addingTimeInterval(-1260), e: Date().addingTimeInterval(-60), i: 0)]
        s.setDraft(d, "lun", "A")
        var fini = false
        let x = try fige(StepFeelSheet(target: FeelTarget(day: "lun", week: "A", block: velo)) { _ in fini = true })
        XCTAssertEqual(x.element("resultat-etape-velo")?.accessibilityLabel, L("Vélo terminé"))
        x.toucher("ressenti-velo-2")
        verifier(x, "ressenti-velo")
        XCTAssertFalse(fini, "les chiffres du vélo attendent « Continuer »")
        x.toucher("continuer-ressenti")
        XCTAssertTrue(fini)
    }
}
