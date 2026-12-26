import SwiftUI
import XCTest
@testable import Muscu37

/// 2.16 : accueil (carte, liste, plein écran), page de l'étape, étape quittée pour une autre, jour de repos
extension ImagesTests {
    private var masque: CGRect { CGRect(x: 14, y: 60, width: 290, height: 24) }

    /// Haut 1 commencée il y a une heure (dans une heure pour l'horloge de la carte, qui reste à 0 min) : étape 1 faite, `n` séries de l'étape 2
    private func commencee(series n: Int, coach: Bool) {
        let blocks = P.day("lun").blocks("A"), f = P.fmt(blocks[0], upper: true, week: "A")
        var d = Draft()
        d.started = Date().addingTimeInterval(20)
        for x in blocks[0].ex { d.res[x + "|" + f] = ExRes(state: "ok") }
        for b in blocks { for x in b.ex { d.kg[x + "|" + P.fmt(b, upper: true, week: "A")] = 20 } }
        let st = P.steps(blocks[1], fmt: "37").enumerated().filter(\.element.work).prefix(n)
        d.times = st.map { i, s in
            let t = Date().addingTimeInterval(Double(i) - 60)
            return TimeMark(b: 1, x: s.ex, l: s.label, w: true, warm: false, s: t, e: t.addingTimeInterval(1), i: i)
        }
        s.data.drafts[Store.today() + "lunA"] = d
        guard coach else { return }
        e.start(day: "lun", week: "A", block: 1, at: s.placeSuivante(day: P.day("lun"), week: "A", block: 1))
        e.minimized = true
    }
    private func fige(_ v: some View, hauteur: CGFloat = 852, ui: UIState = UIState()) throws -> Ecran {
        ExerciseAnimation.figee = true
        FlammeView.figee = true
        addTeardownBlock { @MainActor in ExerciseAnimation.figee = false; FlammeView.figee = false }
        return try ecran(v, hauteur: hauteur, ui: ui)
    }

    func testAccueilListe() throws {
        let x = try fige(TodayView())
        verifier(x, "accueil-liste", masques: [masque])
        x.toucher("muscles-du-jour")
        x.jusqua("muscles de la séance") { x.contient(L("Muscles de la séance")) }
        x.toucher(L("Fermer"))
        // Le nom montre ses muscles, le reste de la ligne déplie l'étape, une seule à la fois
        x.toucher("etape-0")
        x.jusqua("l'étape se déplie") { x.element("coach-0") != nil }
        x.attendre(0.8)
        verifier(x, "accueil-etape", masques: [masque])
        x.toucher("etape-1")
        x.jusqua("l'autre se replie") { x.element("coach-1") != nil && x.element("coach-0") == nil }
        x.toucher("etape-1")
        x.jusqua("elle se replie") { x.element("coach-1") == nil }
        x.toucher("etape-0")
        x.toucher("coach-0")
        x.jusqua("le coach démarre") { self.e.active }
        XCTAssertEqual(e.blockIndex, 0)
    }

    func testAccueilUnJourDeJambes() throws {
        s.data.logs = [LogItem(id: "h", date: D.string(Date().addingTimeInterval(-3 * 86_400)), day: "lun", week: "A",
                               entries: [Entry(ex: "devInc", fmt: "4×5", kg: 20, ok: true, step: 0, res: "ok")])]
        verifier(try fige(TodayView(), hauteur: 500), "accueil-jambes", masques: [masque])
    }

    func testAccueilEtapeEnCoursPuisQuittee() throws {
        commencee(series: 3, coach: true)
        let ui = UIState()
        var x = try fige(TodayView(), ui: ui)
        verifier(x, "accueil-en-cours", masques: [masque])
        // Une autre étape : l'app demande, rien ne change avant la réponse
        launchCoach(store: s, ui: ui, day: P.day("lun"), week: "A", block: 2)
        XCTAssertEqual(e.blockIndex, 1)
        x.jusqua("la question") { x.alerte != nil }
        XCTAssertTrue(x.alerte?.message?.contains("3") == true)
        x.choisir(String(localized: "Rester sur l'étape \(2)"))
        XCTAssertEqual(e.blockIndex, 1)
        launchCoach(store: s, ui: ui, day: P.day("lun"), week: "A", block: 2)
        x.choisir(String(localized: "Passer à l'étape \(3)"))
        XCTAssertTrue(e.active)
        XCTAssertEqual(e.blockIndex, 2)
        XCTAssertEqual(s.draft("lun", "A").gardees, [1], "l'étape 2 est gardée en partie")
        XCTAssertEqual(s.draft("lun", "A").times.filter { $0.b == 1 && $0.w }.count, 3, "ses 3 séries aussi")
        // Aucune série faite à l'étape 3 : on revient à l'étape 2 sans question, à la 4e série
        launchCoach(store: s, ui: ui, day: P.day("lun"), week: "A", block: 1)
        XCTAssertNil(ui.changement)
        XCTAssertEqual(e.blockIndex, 1)
        XCTAssertEqual(e.step?.reps, 6, "3, 4 et 5 sont faites : la suivante a 6 répétitions")
        e.quit()
        x.fermer()
        x = try fige(TodayView())
        verifier(x, "accueil-en-partie", masques: [masque])
    }

    func testAccueilSeanceFinie() throws {
        let b = P.day("lun").blocks("A")
        s.data.logs = [LogItem(id: "f", date: Store.today(), day: "lun", week: "A", entries: b.enumerated().flatMap { i, b in
            b.ex.map { Entry(ex: $0, fmt: P.fmt(b, upper: true, week: "A"), kg: 20, ok: true, step: i, res: "ok") }
        }, start: Date().addingTimeInterval(-81 * 60), end: Date())]
        let x = try fige(TodayView())
        verifier(x, "accueil-finie", masques: [masque])
        x.toucher("seance-suivante")
        x.jusqua("Bas 1 s'affiche") { x.contient(P.day("mar").titleL) }
        XCTAssertFalse(e.active, "rien ne démarre")
    }

    /// « Refaire » la dernière séance du programme : la même semaine, même si le cycle a déjà changé
    func testRefaireGardeLaSemaine() throws {
        let d = P.days.last!, b = d.blocks("A")[0]
        s.data.cycleWeek = "B"
        s.data.logs = [LogItem(id: "f", date: Store.today(), day: d.id, week: "A", entries: b.ex.map { Entry(ex: $0, fmt: P.fmt(b, upper: d.upper, week: "A"), kg: 20, ok: true, step: 0, res: "ok") },
                               start: Date().addingTimeInterval(-3000), end: Date())]
        let x = try fige(TodayView())
        x.toucher("demarrer")
        x.jusqua("le coach démarre") { self.e.active }
        XCTAssertEqual(e.dayId, d.id)
        XCTAssertEqual(e.week, "A")
    }

    func testPleinEcran() throws {
        let x = try fige(TodayView())
        x.toucher("vue-plein")
        x.jusqua("une étape par écran") { x.element("plein-0") != nil }
        x.attendre(0.6)
        verifier(x, "plein-etape1")
        x.toucher("vue-liste")
        x.jusqua("retour à la liste") { x.element("etape-0") != nil }
    }

    /// Les étapes en cours, laissée, à un côté et de vélo ; le petit iPhone aussi
    func testPleinEcranSelonLEtape() throws {
        func plein(_ i: Int, _ hauteur: CGFloat = 852) throws -> Ecran {
            let a = s.accueil("lun", week: "A", saved: nil, ouverte: s.openSession()?.day == "lun", coach: e.active ? e.blockIndex : nil)
            return try fige(PleinEcran(a: a, dayId: .constant("lun"), etape: .constant(i), pleinEcran: .constant(true), voisin: { j in self.s.accueil(j, week: "A", saved: nil, ouverte: false, coach: nil) }, changerSemaine: a.ouverte ? nil : {}, muscles: {}, modifier: {}, conseils: s.advices(day: a.day, week: "A"), revoir: { _ in }, terminer: {}, abandonner: {}, action: { _ in }), hauteur: hauteur)
        }
        verifier(try plein(1, 667), "plein-petit")
        verifier(try plein(4), "plein-cote")
        verifier(try plein(5), "plein-velo")
        commencee(series: 3, coach: true)
        let x = try plein(1)
        verifier(x, "plein-en-cours")
        x.toucher("rond-\(P.day("lun").blocks("A")[1].ex[0])-7")
        x.jusqua("la petite feuille du coach") { x.element("aller-serie") != nil }
        x.toucher("aller-serie")
        x.jusqua("le coach y va et s'ouvre") { self.e.step?.reps == 7 && !self.e.minimized }
        e.abandonnerEtape(garder: true)
        verifier(try plein(1), "plein-en-partie")
        verifier(try plein(6), "plein-fin")
        var d = s.draft("lun", "A")
        d.gardees = []
        for b in P.day("lun").blocks("A") { for x in b.ex { d.res[x + "|" + P.fmt(b, upper: true, week: "A")] = ExRes(state: "ok") } }
        s.data.drafts[Store.today() + "lunA"] = d
        verifier(try plein(6), "plein-bravo")
        verifier(try plein(1), "plein-faite")
        s.data.drafts = [:]
        let f = P.day("lun").blocks("A")[0]
        s.data.logs = [LogItem(id: "c", date: D.string(Date().addingTimeInterval(-2 * 86_400)), day: "sam", week: "B",
                               entries: f.ex.map { Entry(ex: $0, fmt: "4×5", kg: 40, ok: true, step: 0, res: "ok", feel: 0) })]
        let y = try plein(0)
        XCTAssertNotNil(y.element("revoir-\(f.ex[0])"))
        verifier(y, "plein-charges")
        // Rien ne change sans réponse ; la réponse fait disparaître le conseil
        let c = try XCTUnwrap(s.advices(day: P.day("lun"), week: "A").first), z = try fige(ConseilSheet(conseil: c, dayId: "lun", week: "A"), hauteur: 330)
        verifier(z, "conseil")
        XCTAssertNil(s.draft("lun", "A").kg[c.key])
        z.toucher("conseil-passer")
        XCTAssertEqual(s.draft("lun", "A").kg[c.key], c.to)
    }

    /// Une bulle par écran ; « Passer » l'arrête pour cette ouverture, « Ne plus afficher » pour de bon, l'Aide la ramène
    func testGuide() throws {
        let g = Guide.shared, avant = UserDefaults.standard.object(forKey: "guideTermine")
        g.actif = true
        g.revoir()
        addTeardownBlock { @MainActor in g.revoir(); g.actif = false; UserDefaults.standard.set(avant, forKey: "guideTermine") }
        let x = try fige(TodayView())
        x.jusqua("première bulle") { x.element("guide-suivant") != nil }
        verifier(x, "guide-1", masques: [masque])
        x.toucher("guide-suivant")
        x.jusqua("elle se ferme") { x.element("guide-suivant") == nil }
        XCTAssertFalse(g.montre(.demarrer))
        XCTAssertTrue(g.montre(.serie), "la suite vient sur l'écran suivant")
        x.fermer()
        s.maintenant = { [jeudi] in jeudi }
        s.data.logs = seances(jeudi, avant: [2, 4])
        let y = try fige(SerieSheet())
        // Bouton « OK » couvert : iOS dessine son verre tantôt clair, tantôt transparent sous le voile
        verifier(y, "guide-4", masques: [CGRect(x: 316, y: 54, width: 66, height: 54)])
        y.toucher("guide-suivant")
        XCTAssertFalse(g.termine, "« Ne plus afficher » n'est jamais coché tout seul")
        g.revoir()
        g.suivant(.flamme, plusAfficher: true)
        XCTAssertTrue(g.termine)
        g.revoir()
        g.passer(plusAfficher: false)
        XCTAssertFalse(Guide.Bulle.allCases.contains(where: g.montre))
        XCTAssertFalse(g.termine, "il revient à la prochaine ouverture")
    }

    /// Superset : entre les deux machines, l'anneau du repos (le liquide est réservé à l'étape suivante)
    func testChangeDePoste() throws {
        commencee(series: 0, coach: true)
        let i = try XCTUnwrap(e.steps.firstIndex { $0.label == L("Change de poste") })
        e.jump(to: i)
        e.minimized = false
        let x = try fige(CoachView())
        x.jusqua("le décompte") { x.contient(L("Change de poste")) }
        x.toucher("passer")
        XCTAssertEqual(e.at, i + 1)
        XCTAssertTrue(e.step?.work == true)
    }

    /// « Dernière : … » et la séance abandonnée, sur l'accueil
    func testDerniereSeanceEtAbandon() throws {
        s.data.logs = [LogItem(id: "h", date: D.string(Date().addingTimeInterval(-86_400)), day: "sam", week: "A",
                               entries: [Entry(ex: "superSquat", fmt: "4×5", kg: 60, ok: true, step: 1, res: "ok")])]
        commencee(series: 3, coach: false)
        s.abandonSession(day: "lun", week: "A", coach: nil)
        let x = try fige(TodayView())
        XCTAssertNotNil(x.element("derniere-seance"))
        XCTAssertNotNil(x.element("restaurer-seance"))
        verifier(x, "accueil-abandon", masques: [masque, CGRect(x: 60, y: 130, width: 200, height: 70)])
    }

    /// Repos seulement si des jours sont choisis dans Rappels, et si la flamme ne risque rien
    func testJourDeRepos() throws {
        s.maintenant = { [jeudi] in jeudi }
        s.data.logs = seances(jeudi, avant: Array(stride(from: 30, through: 1, by: -1)))
        XCTAssertNil(s.repos(jeudi), "aucun jour choisi")
        var r = Rappel.preset(.seance)
        r.start = jeudi.addingTimeInterval(-30 * 86_400)
        r.days = [4]
        s.data.rappels = [r]
        XCTAssertNil(s.repos(jeudi), "séance prévue le jeudi")
        s.data.rappels[0].days = [6]
        let samedi = try XCTUnwrap(s.repos(jeudi))
        XCTAssertEqual(Calendar.current.component(.day, from: samedi), 12)
        var demarre = false
        let x = try fige(ReposView(prochaine: samedi, voir: {}, demarrer: { demarre = true }).padding(16).frame(maxWidth: .infinity, maxHeight: .infinity).background(T.bg), hauteur: 560)
        verifier(x, "repos")
        x.toucher("repos-demarrer")
        XCTAssertTrue(demarre)
        s.data.rappels[0].on = false
        XCTAssertNil(s.repos(jeudi))
    }
}
