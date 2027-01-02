import SwiftUI
import XCTest
@testable import Muscu37

/// 2.16 : accueil (carte, liste, plein écran), page de l'étape, étape quittée pour une autre, jour de repos
extension ImagesTests {
    private var masque: CGRect { CGRect(x: 14, y: 60, width: 296, height: 30) }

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
    func fige(_ v: some View, hauteur: CGFloat = 852, ui: UIState = UIState()) throws -> Ecran {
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
        x.jusqua("l'étape se déplie") { x.element("muscles-etape-0") != nil }
        XCTAssertNil(x.element("coach-0"), "« Démarrer », en haut, lance déjà cette étape")
        x.attendre(0.8)
        verifier(x, "accueil-etape", masques: [masque])
        x.toucher("etape-1")
        x.jusqua("l'autre se replie") { x.element("coach-1") != nil && x.element("muscles-etape-0") == nil }
        x.toucher("etape-1")
        x.jusqua("elle se replie") { x.element("coach-1") == nil }
        // Le dessin ouvre les muscles de l'étape
        x.toucher("etape-0")
        x.toucher("muscles-etape-0")
        x.jusqua("muscles de l'étape") { x.contient(L("Muscles de l'étape")) }
        x.toucher("fermer")
        x.toucher("etape-1")
        x.toucher("coach-1")
        x.jusqua("le coach démarre") { self.e.active }
        XCTAssertEqual(e.blockIndex, 1)
    }

    /// Étape changée pour aujourd'hui : « Remettre » sous ses exercices
    func testEtapeModifieeAujourdhui() throws {
        s.editer("lun", week: "A") { p, d in Edition.retirer(p[0].ex[1], de: p[0].id, &p, jour: d) }
        let x = try fige(TodayView())
        verifier(x, "accueil-modifiee", masques: [masque])
        x.toucher("modifiee-0")
        x.choisir(L("Remettre"))
        x.jusqua("l'étape est remise") { x.element("modifiee-0") == nil }
        XCTAssertEqual(P.day("lun").blocks("A")[0].ex.count, 2)
    }

    /// Lancée sans charge : l'étape se déplie, son champ entouré de rouge
    func testChargeManquante() throws {
        let ui = UIState(), x = try fige(TodayView(), ui: ui)
        launchCoach(store: s, ui: ui, day: P.day("lun"), week: "A", block: 4)
        XCTAssertFalse(e.active)
        x.jusqua("la raison") { x.contient(L("Indique la charge pour lancer le coach")) }
        x.attendre(1.5)
        verifier(x, "accueil-charge-manquante", masques: [masque])
    }

    /// Terminer sans rien avoir fait : un message, et la séance continue
    func testRienAEnregistrer() throws {
        e.start(day: "lun", week: "A", block: 0)
        e.minimized = true
        let x = try fige(TodayView())
        x.toucher("terminer")
        x.jusqua("le message") { x.element("rien-a-enregistrer") != nil }
        verifier(x, "accueil-rien", masques: [masque])
        XCTAssertTrue(e.active, "le coach n'est pas arrêté")
        x.jusqua("le message s'efface") { x.element("rien-a-enregistrer") == nil }
    }

    /// Étape faite, en partie, non faite : trois ronds, trois traits
    func testAccueilTroisResultats() throws {
        commencee(series: 0, coach: false)
        let k = Store.today() + "lunA", b = P.day("lun").blocks("A")
        for x in b[1].ex { s.data.drafts[k]?.res[x + "|37"] = ExRes(state: "part") }
        for x in b[2].ex { s.data.drafts[k]?.res[x + "|37"] = ExRes(state: "skip") }
        verifier(try fige(TodayView()), "accueil-resultats", masques: [masque])
    }

    func testMuscles() throws {
        let m = Anatomy.muscles(P.day("lun").blocks("A").flatMap(\.ex))
        verifier(try fige(MusclesDetailSheet(title: L("Muscles de la séance"), primary: m.primary, support: m.support)), "muscles-seance")
        verifier(try fige(MuscleSheet(ex: "poulPecs")), "muscles-exercice")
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
        verifier(x, "plein-etape1", masques: [masque])
        x.toucher("vue-liste")
        x.jusqua("retour à la liste") { x.element("etape-0") != nil }
    }

    /// Les étapes en cours, laissée, à un côté et de vélo ; le petit iPhone aussi
    func testPleinEcranSelonLEtape() throws {
        func plein(_ i: Int, _ hauteur: CGFloat = 852) throws -> Ecran {
            UserDefaults.standard.set(true, forKey: "accueilPleinEcran")   // remis comme avant à la fin du test
            return try fige(TodayView(pageEtape: i), hauteur: hauteur)
        }
        // MAQUETTE
        func maquette(_ i: Int, _ nom: String) throws {
            s.charge("poulPecs", "37", "lun", "A").wrappedValue = 7.5
            let x = try plein(i)
            x.fenetre.rootViewController?.additionalSafeAreaInsets.bottom = 50
            x.attendre(1)
            verifier(x, nom)
        }
        s.charge("facePull", P.fmt(P.day("lun").blocks("A")[4], upper: true, week: "A"), "lun", "A").wrappedValue = 12
        try maquette(4, "maquette-75-2")
        try maquette(5, "maquette-75-3")
        s.data.drafts = [:]
        // FIN MAQUETTE
        verifier(try plein(1, 667), "plein-petit", masques: [masque])
        verifier(try plein(4), "plein-cote", masques: [masque])
        verifier(try plein(5), "plein-velo", masques: [masque])
        // iPhone SE, charge longue : les ronds ne touchent pas « Modifier »
        s.charge("poulPecs", "37", "lun", "A").wrappedValue = 102.5
        verifier(try fige(TodayView(pageEtape: 1).frame(width: 375), hauteur: 667), "plein-petit-charge", masques: [masque])
        s.data.drafts = [:]
        commencee(series: 3, coach: true)
        let x = try plein(1)
        verifier(x, "plein-en-cours", masques: [masque])
        x.toucher("rond-\(P.day("lun").blocks("A")[1].ex[0])-7")
        x.jusqua("la petite feuille du coach") { x.element("aller-serie") != nil }
        x.toucher("aller-serie")
        x.jusqua("le coach y va et s'ouvre") { self.e.step?.reps == 7 && !self.e.minimized }
        e.abandonnerEtape(garder: true)
        verifier(try plein(1), "plein-en-partie", masques: [masque])
        try maquette(1, "maquette-75-1")
        verifier(try plein(6), "plein-fin", masques: [masque])
        var d = s.draft("lun", "A")
        d.gardees = []
        for b in P.day("lun").blocks("A") { for x in b.ex { d.res[x + "|" + P.fmt(b, upper: true, week: "A")] = ExRes(state: "ok") } }
        s.data.drafts[Store.today() + "lunA"] = d
        verifier(try plein(6), "plein-bravo", masques: [masque])
        verifier(try plein(1), "plein-faite", masques: [masque])
        s.data.drafts = [:]
        let f = P.day("lun").blocks("A")[0]
        s.data.logs = [LogItem(id: "c", date: D.string(Date().addingTimeInterval(-2 * 86_400)), day: "sam", week: "B",
                               entries: f.ex.map { Entry(ex: $0, fmt: "4×5", kg: 40, ok: true, step: 0, res: "ok", feel: 0) })]
        let y = try plein(0)
        // Un Mac lent construit la page plus tard (raté puis réussi trois fois)
        y.jusqua("le conseil de charge") { y.element("revoir-\(f.ex[0])") != nil }
        verifier(y, "plein-charges", masques: [masque])
        // Rien ne change sans réponse ; la réponse fait disparaître le conseil
        let c = try XCTUnwrap(s.advices(day: P.day("lun"), week: "A").first), z = try fige(ConseilSheet(conseil: c, dayId: "lun", week: "A"), hauteur: 410)
        verifier(z, "conseil")
        XCTAssertNil(s.draft("lun", "A").kg[c.key])
        z.toucher("conseil-passer")
        XCTAssertEqual(s.draft("lun", "A").kg[c.key], c.to)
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
