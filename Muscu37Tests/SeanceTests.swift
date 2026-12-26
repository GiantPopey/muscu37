import XCTest
@testable import Muscu37

/// 2.14 : étape abandonnée, séance restaurable 24 h, inactivité déduite, séance finie affichée 24 h, un côté à la fois, glaçon
@MainActor
final class SeanceTests: XCTestCase {
    private var s: Store { Store.shared }
    private var garde = DataFile()

    override func setUp() async throws {
        garde = s.data
        s.data = DataFile()
        s.applyProgram()
    }
    override func tearDown() async throws {
        s.data = garde
        s.applyProgram()
        s.save()
    }

    private func marque(_ b: Int, _ x: String, _ l: String, _ fin: Date?, _ i: Int? = nil) -> TimeMark {
        TimeMark(b: b, x: x, l: l, w: true, warm: false, s: (fin ?? Date()).addingTimeInterval(-30), e: fin, i: i)
    }
    /// Première étape 3/7 de Haut A
    private func etape37() -> (i: Int, b: Block) {
        let b = P.day("lun").blocks("A")
        let i = b.firstIndex { $0.kind == .k37 }!
        return (i, b[i])
    }

    /// Exemple validé : 13 h 30 – 15 h, restaurée à 20 h, finie à 20 h 30 : 2 h
    func testInactiviteDeduiteApresRestauration() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        func h(_ x: Double) -> Date { t0.addingTimeInterval(x * 3600) }
        var avant = Draft()
        avant.started = h(0)
        avant.times = [marque(0, "rowing", "3", h(1.5))]
        avant.touche = h(1.5)
        var d = avant
        d.deduire(depuis: avant, jusque: nil, now: h(6.5))
        XCTAssertEqual(d.coupures, [Coupure(s: h(1.5), e: h(6.5))])
        var l = LogItem(id: "x", date: "2027-01-15", day: "lun", week: "A", entries: [])
        l.start = h(0); l.end = h(7); l.coupures = d.coupures
        XCTAssertEqual(l.duree, 2 * 3600)
        // Santé : une seule séance, la coupure en pause
        let span = Sante.strengthSpan(start: h(0), end: h(7), bikes: Sante.pauses(l))
        XCTAssertEqual(span.pauses, [DateInterval(start: h(1.5), end: h(6.5))])

        // Moins de 30 min : le temps compte
        d = avant; d.deduire(depuis: avant, jusque: nil, now: h(1.9))
        XCTAssertTrue(d.coupures.isEmpty)
        // Un vélo de 40 min est en cours : ce n'est pas de l'inactivité
        d = avant; d.deduire(depuis: avant, jusque: h(2.2), now: h(2.21))
        XCTAssertTrue(d.coupures.isEmpty)
        // Étapes déclarées faites pendant l'absence : le temps reste compté
        avant.coupures = [Coupure(s: h(1.5), e: h(3))]
        d = avant; d.declared = [1]; d.deduire(depuis: avant, jusque: nil, now: h(3.01))
        XCTAssertTrue(d.coupures.isEmpty)
        // La pause du coach n'est pas déduite deux fois
        avant.coupures = []
        d = avant; d.pausedSecs = 5 * 3600; d.deduire(depuis: avant, jusque: nil, now: h(6.5))
        XCTAssertEqual(d.pausedSecs, 0)
    }

    /// « Oui » : série finie = « En partie », aucune série finie = « Non fait » ; l'étape reprend à la première série pas faite
    func testEtapeGardeeEnPartiePuisReprise() {
        let (i, b) = etape37()
        XCTAssertEqual(b.ex.count, 2)
        let now = Date()
        var d = Draft()
        d.started = now
        d.times = [marque(i, b.ex[0], "3 a", now, 0), marque(i, b.ex[0], "4 a", now, 2), marque(i, b.ex[0], "5 a", nil, 4)]
        s.setDraft(d, "lun", "A")
        s.garderEtape(day: "lun", week: "A", block: i)
        d = s.draft("lun", "A")
        XCTAssertEqual(d.res[b.ex[0] + "|37"], ExRes(state: "part", last: [4]), "La série en cours ne compte pas")
        XCTAssertEqual(d.res[b.ex[1] + "|37"]?.state, "skip")
        XCTAssertEqual(d.gardees, [i])
        let at = s.reprendreEtape(day: P.day("lun"), week: "A", block: i)
        XCTAssertEqual(P.steps(b, fmt: "37")[at].reps, 5)
        XCTAssertTrue(s.draft("lun", "A").res.isEmpty)
    }

    /// Bord droit : la série sautée ne compte pas ; une série finie le reste en revenant en arrière, et compte une fois si on la refait
    func testSerieSauteePasComptee() {
        let e = CoachEngine.shared
        e.start(day: "lun", week: "A", block: 0, warm: false)
        defer { e.quit() }
        e.advance(timed: false)
        XCTAssertEqual(e.seriesFinies, 0)
        XCTAssertEqual(e.compte?.hasPrefix("0/8"), true)
        e.advance()          // repos passé
        e.advance()          // 2e série faite
        XCTAssertEqual(e.seriesFinies, 1)
        XCTAssertEqual(e.faites, [2])
        e.jump(to: 2)
        XCTAssertEqual(e.seriesFinies, 1)
        e.advance()
        XCTAssertEqual(e.seriesFinies, 1)
        let b = P.day("lun").blocks("A")[0]
        XCTAssertEqual(Store.partial(s.draft("lun", "A").times, block: 0, ex: b.ex[1], b: b)?.last, [1])
        XCTAssertNil(Store.partial(s.draft("lun", "A").times, block: 0, ex: b.ex[0], b: b))
    }

    /// 3/7 avec la série de 5 sautée : « En partie », jamais « Tout réussi »
    func testCycleAvecUneSerieSautee() {
        let n = Date(), b = Block(kind: .k37, ex: ["rowing"])
        let l = [3, 4, 6, 7, 3, 4, 5, 6, 7].map { marque(0, "rowing", "\($0) répétitions", n) }
        XCTAssertEqual(Store.partial(l, block: 0, ex: "rowing", b: b), ExRes(state: "part", last: [6, 7]))
        // Refaite après coup : elle reprend sa place
        let places = [3, 4, 6, 7, 3, 4, 5, 6, 7].enumerated().map { k, r in marque(0, "rowing", "\(r) répétitions", n, k < 2 ? k * 2 : (k + 1) * 2) }
        XCTAssertEqual(Store.partial(places + [marque(0, "rowing", "5 répétitions", n, 4)], block: 0, ex: "rowing", b: b)?.state, "ok")
    }

    /// 14 h 00 – 14 h 20, une étape faite sans l'appli, retour à 15 h 20, fin à 15 h 50 : 20 min + durée prévue + 30 min
    func testDureeAvecEtapeCocheePendantLAbsence() throws {
        let fin = Date(), t0 = fin.addingTimeInterval(-110 * 60), retour = t0.addingTimeInterval(80 * 60)
        func duree(_ blocs: [Int]) -> TimeInterval {
            s.data.drafts = [:]
            var d = Draft()
            d.started = t0
            d.times = [marque(0, "devInc", "x", t0.addingTimeInterval(20 * 60), 0)]
            d.touche = t0.addingTimeInterval(20 * 60)
            s.data.drafts[D.string(t0) + "lunA"] = d
            s.declare(day: "lun", week: "A", blocks: blocs, kg: [:], confirmed: false, now: retour)
            var l = s.buildLog(day: P.day("lun"), week: "A", s.draft("lun", "A"))
            l.end = fin
            return l.duree ?? 0
        }
        let b = P.day("lun").blocks("A")
        XCTAssertEqual(duree([1]), (50 + P.minutes(b[1])) * 60, accuracy: 2)
        XCTAssertEqual(duree([]), 50 * 60, accuracy: 2, "Rien de fait : l'absence ne compte pas")
        XCTAssertEqual(duree([1, 2, 3, 4, 5]), 110 * 60, accuracy: 2, "Jamais plus que l'absence")
        // Reprise à la série qui suit la dernière finie
        XCTAssertEqual(s.placeSuivante(day: P.day("lun"), week: "A", block: 0), 2)
    }

    /// Le coach se ferme seul après une longue absence : ce n'est pas une action
    func testFermetureAutomatiqueNEstPasUneAction() throws {
        func il(_ y: Double) -> Date { Date().addingTimeInterval(-y * 60) }
        func brouillon(_ ouverte: TimeMark) {
            var d = Draft()
            d.started = il(80)
            d.times = [marque(0, "devInc", "x", il(62), 0), ouverte]
            d.touche = il(62)
            s.data.drafts = [D.string(il(80)) + "lunA": d]
        }
        // Série ouverte et téléphone oublié
        brouillon(TimeMark(b: 0, x: "tirageHoriz", l: "x", w: true, warm: false, s: il(62), e: nil, i: 2))
        s.fermerSansAction(day: "lun", week: "A", pause: nil)
        XCTAssertEqual(s.draft("lun", "A").times.count, 1)
        XCTAssertEqual(try XCTUnwrap(s.catchUp()).away, 62 * 60, accuracy: 5, "L'absence court toujours")
        // Repos en pause, puis une étape faite sans l'appli : 20 min + sa durée prévue
        brouillon(TimeMark(b: 0, x: "", l: "", w: false, warm: false, s: il(62), e: nil, i: 1))
        s.fermerSansAction(day: "lun", week: "A", pause: il(60))
        s.declare(day: "lun", week: "A", blocks: [1], kg: [:], confirmed: false)
        let l = s.buildLog(day: P.day("lun"), week: "A", s.draft("lun", "A"))
        XCTAssertEqual(l.duree ?? 0, (20 + P.minutes(P.day("lun").blocks("A")[1])) * 60, accuracy: 5)
        // Vélo de 40 min qui tourne encore : pas d'absence ; échauffement oublié : absence
        brouillon(TimeMark(b: 5, x: "velo", l: "", w: false, warm: false, s: il(31), e: nil, i: 0))
        func coach(_ warm: Bool) -> CoachSave { CoachSave(date: Store.today(), day: "lun", week: "A", block: 5, at: 0, end: il(-9), paused: nil, free: nil, warm: warm) }
        s.data.coach = coach(false)
        XCTAssertNil(s.catchUp())
        s.data.coach = coach(true)
        XCTAssertNotNil(s.catchUp())
        s.data.coach = nil
        // Le moteur passe bien par là
        s.data.drafts = [:]
        let e = CoachEngine.shared
        e.start(day: "lun", week: "A", block: 0, warm: false)
        let avant = s.draft("lun", "A").touche
        e.quit(auto: true)
        XCTAssertEqual(s.draft("lun", "A").touche, avant)
        XCTAssertFalse(e.active)
    }

    /// Charge inconnue notée 0 : elle ne devient pas la charge proposée la fois suivante
    func testChargeInconnueNonReprise() {
        s.data.logs = [LogItem(id: "x", date: "2026-12-01", day: "lun", week: "A", entries: [Entry(ex: "facePull", fmt: "cl", kg: 0, ok: true, step: 4, res: "ok")])]
        XCTAssertEqual(s.startKg("facePull", "cl"), P.defaults["facePull"])
    }

    /// Vélo abandonné : les minutes pédalées sont gardées, en partie
    func testVeloGardeEnPartie() {
        let day = P.day("lun"), i = day.blocks("A").firstIndex { $0.kind == .cardio }!, b = day.blocks("A")[i], t = Date()
        var d = Draft()
        d.started = t
        d.times = [TimeMark(b: i, x: b.ex[0], l: "", w: false, warm: false, s: t.addingTimeInterval(-12 * 60), e: t)]
        s.setDraft(d, "lun", "A")
        s.garderEtape(day: "lun", week: "A", block: i)
        let r = s.draft("lun", "A").res[b.ex[0] + "|" + P.fmt(b, upper: true, week: "A")]
        XCTAssertEqual(r?.state, "part")
        XCTAssertEqual(r?.mins, 12)
        XCTAssertEqual(s.draft("lun", "A").gardees, [i])
    }

    /// Une partie du corps ne s'échauffe qu'une fois : étape faite ou cochée, ou échauffement interrompu après 3 min
    func testEchauffementProposeUneFoisParPartie() {
        let day = P.day("mar"), blocs = day.blocks("A"), now = Date()
        let bas = blocs.indices.filter { P.region(blocs[$0], dayUpper: day.upper) == "bas" }
        let i = bas[0]
        XCTAssertFalse(s.echauffe("bas", day: day, week: "A", Draft()))
        var d = Draft()
        d.times = [marque(i, blocs[i].ex[0], "x", now)]
        XCTAssertTrue(s.echauffe("bas", day: day, week: "A", d), "Série faite")
        XCTAssertFalse(s.echauffe("haut", day: day, week: "A", d))
        d = Draft()
        d.res[blocs[i].ex[0] + "|" + P.fmt(blocs[i], upper: day.upper, week: "A")] = ExRes(state: "ok")
        XCTAssertTrue(s.echauffe("bas", day: day, week: "A", d), "Étape cochée à la main")
        func chrono(_ secs: Double) -> Draft {
            var x = Draft()
            x.times = [TimeMark(b: i, x: "", l: "", w: false, warm: true, s: now.addingTimeInterval(-secs), e: now)]
            return x
        }
        XCTAssertFalse(s.echauffe("bas", day: day, week: "A", chrono(60)))
        XCTAssertTrue(s.echauffe("bas", day: day, week: "A", chrono(200)))
    }

    /// « Non » : seule cette étape est effacée
    func testEtapeEffaceeSeule() {
        let (i, b) = etape37()
        let k = b.ex[0] + "|37", now = Date()
        var d = Draft()
        d.started = now
        d.times = [marque(i, b.ex[0], "3 a", now), marque(i + 1, "autre", "3 a", now)]
        d.res = [k: ExRes(state: "part"), "autre|37": ExRes(state: "ok")]
        d.kg = [k: 40, "autre|37": 20]
        s.setDraft(d, "lun", "A")
        s.effacerEtape(day: "lun", week: "A", block: i)
        d = s.draft("lun", "A")
        XCTAssertNil(d.res[k]); XCTAssertNil(d.kg[k])
        XCTAssertEqual(d.times.map(\.b), [i + 1])
        XCTAssertEqual(d.kg["autre|37"], 20)
        XCTAssertNotNil(d.started)
    }

    /// Les deux côtés font une série ; seulement le gauche : la série ne compte pas
    func testSerieUnCoteFinieAvecLesDeuxCotes() {
        let n = Date(), b = Block(kind: .k37, ex: ["fentesHack"])
        let m = [marque(0, "fentesHack", "3 g", n), marque(0, "fentesHack", "3 d", n), marque(0, "fentesHack", "4 g", n)]
        XCTAssertEqual(Store.partial(m, block: 0, ex: "fentesHack", b: b)?.last, [3])
        XCTAssertNil(Store.partial([m[0]], block: 0, ex: "fentesHack", b: b))
        let c = Block(kind: .classic, ex: ["vLateral"], sets: 1)
        XCTAssertEqual(Store.partial((0..<2).map { _ in marque(0, "vLateral", "x", n) }, block: 0, ex: "vLateral", b: c)?.state, "ok")
    }

    /// Abandon puis restauration : tout revient, même le lendemain ; la copie ne vit que 24 h
    func testAbandonRestaurable24h() {
        let t = Date().addingTimeInterval(-8 * 3600)
        var d = Draft()
        d.started = t
        d.res = ["rowing|37": ExRes(state: "ok", feel: 2)]
        d.kg = ["rowing|37": 25]
        d.times = [marque(1, "rowing", "3", t.addingTimeInterval(1800))]
        d.touche = t.addingTimeInterval(1800)
        let cle = D.string(t) + "lunA"
        s.data.abandon = Abandon(date: t.addingTimeInterval(1800), day: "lun", week: "A", cle: cle, draft: d)
        XCTAssertEqual(s.restaurerSeance(), "lun")
        XCTAssertNil(s.data.abandon)
        let o = s.openSession()
        XCTAssertEqual(o?.day, "lun")
        XCTAssertEqual(o?.draft.res, d.res)
        XCTAssertEqual(o?.draft.kg, d.kg)
        XCTAssertEqual(o?.draft.started, t, "La séance garde son heure de début")
        XCTAssertEqual(s.draftDate("lun", "A"), D.string(t), "et sa date")
        XCTAssertEqual(o?.draft.isOpen(), true, "Les 6 h repartent de la restauration")
        XCTAssertEqual(o?.draft.coupures.count, 1)
        // Survit à un enregistrement sur le disque
        let relu = try? JSONDecoder().decode(DataFile.self, from: JSONEncoder().encode(s.data))
        XCTAssertNotNil(relu?.drafts[cle]?.reouverte)

        s.abandonSession(day: "lun", week: "A")
        XCTAssertNil(s.openSession())
        XCTAssertEqual(s.data.abandon?.draft.res, d.res)
        s.data.abandon?.date = Date().addingTimeInterval(-25 * 3600)
        XCTAssertNil(s.restaurerSeance(), "Plus de 24 h")
        s.closeStaleDrafts()
        XCTAssertNil(s.data.abandon)
        // Rien de fait : rien à restaurer
        var vide = Draft(); vide.started = Date()
        s.setDraft(vide, "lun", "A")
        s.abandonSession(day: "lun", week: "A")
        XCTAssertNil(s.data.abandon)
    }

    /// Relecture de la 2.16 : étape laissée en partie quand tout le reste est fait, résultat noté à la main, conseils, minutes de vélo
    @MainActor func testEtapeEnPartieResteAReprendre() {
        let day = P.day("lun"), blocks = day.blocks("A")
        var d = Draft()
        d.started = Date().addingTimeInterval(-3000)
        for (i, b) in blocks.enumerated() where i != 1 { for x in b.ex { d.res[x + "|" + P.fmt(b, upper: true, week: "A")] = ExRes(state: "ok") } }
        let st = P.steps(blocks[1], fmt: "37").enumerated().filter(\.element.work).prefix(3)
        d.times = st.map { i, m in TimeMark(b: 1, x: m.ex, l: m.label, w: true, warm: false, s: Date().addingTimeInterval(-60), e: Date().addingTimeInterval(-30), i: i) }
        s.setDraft(d, "lun", "A")
        s.garderEtape(day: "lun", week: "A", block: 1)
        let a = s.accueil("lun", week: "A", saved: nil, ouverte: true, coach: nil)
        XCTAssertEqual(a.prochaine, 1, "l'étape gardée est la prochaine")
        XCTAssertFalse(a.aEnregistrer, "pas de « Bravo » tant qu'elle attend")
        XCTAssertEqual(s.etapesRestantes(day, "A", apres: 5), [1])
        XCTAssertEqual(P.steps(blocks[1], fmt: "37")[s.reprise(day: day, week: "A", block: 1)].reps, 6)
    }

    @MainActor func testChangerDEtapeGardeUnResultatNoteALaMain() {
        let day = P.day("lun"), b = day.blocks("A")[1], e = CoachEngine.shared, ui = UIState()
        var d = Draft()
        d.started = Date()
        for x in day.blocks("A") { for y in x.ex { d.kg[y + "|" + P.fmt(x, upper: true, week: "A")] = 20 } }
        d.times = [TimeMark(b: 1, x: b.ex[0], l: "3", w: true, warm: false, s: Date().addingTimeInterval(-30), e: Date(), i: 0)]
        for x in b.ex { d.res[x + "|37"] = ExRes(state: "ok", feel: 1) }
        s.setDraft(d, "lun", "A")
        e.start(day: "lun", week: "A", block: 1, at: 2)
        defer { if e.active { e.quit() } }
        launchCoach(store: s, ui: ui, day: day, week: "A", block: 2, accord: true)
        XCTAssertEqual(e.blockIndex, 2)
        XCTAssertEqual(s.draft("lun", "A").res[b.ex[0] + "|37"]?.state, "ok")
        XCTAssertEqual(s.draft("lun", "A").res[b.ex[0] + "|37"]?.feel, 1)
        XCTAssertTrue(s.draft("lun", "A").gardees.isEmpty)
    }

    func testConseilsSeulementAvantLEtape() {
        let day = P.day("lun"), b = day.blocks("A")[0], f = P.fmt(b, upper: true, week: "A")
        s.data.logs = [LogItem(id: "c", date: D.string(Date().addingTimeInterval(-2 * 86_400)), day: "sam", week: "B",
                               entries: b.ex.map { Entry(ex: $0, fmt: f, kg: 40, ok: true, step: 0, res: "ok", feel: 0) })]
        XCTAssertEqual(s.conseils(day: day, week: "A").count, 2)
        var d = Draft()
        d.swap[b.ex[1]] = "poulPecs"
        s.setDraft(d, "lun", "A")
        XCTAssertEqual(s.conseils(day: day, week: "A").map(\.ex), [b.ex[0]], "exercice remplacé : pas le conseil d'un autre")
        d.times = [TimeMark(b: 0, x: b.ex[0], l: "1", w: true, warm: false, s: Date(), e: Date(), i: 0)]
        s.setDraft(d, "lun", "A")
        XCTAssertTrue(s.conseils(day: day, week: "A").isEmpty, "étape commencée : la charge du jour ne change plus par erreur")
    }

    func testTerminerPendantLeVeloGardeSesMinutes() throws {
        let day = P.day("lun"), i = try XCTUnwrap(day.blocks("A").firstIndex { $0.kind == .cardio })
        var d = Draft()
        d.started = Date().addingTimeInterval(-700)
        d.times = [TimeMark(b: i, x: "velo", l: "Allure tranquille", w: false, warm: false, s: Date().addingTimeInterval(-600), e: Date(), i: 0)]
        let e = try XCTUnwrap(s.buildLog(day: day, week: "A", d).entries.first { $0.step == i })
        XCTAssertEqual(e.result, "part")
        XCTAssertEqual(e.mins, 10)
        // App fermée par iOS pendant le vélo, rouverte le lendemain : jamais plus que la durée prévue
        d.times[0].s = Date().addingTimeInterval(-10 * 3600)
        d.times[0].e = nil
        XCTAssertEqual(s.buildLog(day: day, week: "A", d, live: false).entries.first { $0.step == i }?.mins, Int(P.minutes(day.blocks("A")[i])))
    }

    /// Séance finie : affichée cochée pendant 24 h, puis la suivante ; la dernière du programme garde sa semaine
    func testSeanceFinieAffichee24h() {
        let dernier = P.days.last!.id, week = s.week
        let b = P.day(dernier).blocks(week)[0], f = P.fmt(b, upper: P.day(dernier).upper, week: week)
        var d = Draft()
        d.started = Date().addingTimeInterval(-600)
        d.res[b.ex[0] + "|" + f] = ExRes(state: "ok")
        d.kg[b.ex[0] + "|" + f] = 42
        s.setDraft(d, dernier, week)
        let l = s.finishSession(day: P.day(dernier), week: week)
        XCTAssertNotEqual(s.week, week, "La semaine change")
        XCTAssertEqual(s.jourAffiche(), dernier)
        XCTAssertEqual(s.todayLog(dernier)?.week, week, "« Refaire » garde la semaine de la séance")
        XCTAssertEqual(s.nextDayId(), P.days.first!.id)
        let vu = s.brouillon(de: l!)
        XCTAssertEqual(vu.res[b.ex[0] + "|" + f]?.state, "ok")
        XCTAssertEqual(vu.kg[b.ex[0] + "|" + f], 42)
        XCTAssertEqual(s.jourAffiche(Date().addingTimeInterval(25 * 3600)), P.days.first!.id)
    }

    /// Exercice créé « un côté à la fois » : suivi par le coach, exporté, importé, effacé avec le programme
    func testExerciceCreeUnCote() throws {
        let id = try XCTUnwrap(s.addCustom("Fente sautée", unCote: true))
        XCTAssertTrue(P.unCote(id))
        let json = s.exportJSON([.programme])
        s.reset([.programme])
        XCTAssertFalse(P.unCote(id))
        XCTAssertNotNil(s.importJSON(json))
        XCTAssertTrue(P.unCote(id))
        XCTAssertFalse(P.unCote(try XCTUnwrap(s.addCustom("Autre"))))
    }

    /// Niveau d'arrivée d'un achat
    func testNiveauApresAchat() {
        XCTAssertEqual(Rewards.niveau(0), 1)
        XCTAssertEqual(Rewards.niveau(299), 1)
        XCTAssertEqual(Rewards.niveau(300), 2)
        XCTAssertEqual(Rewards.niveau(10_000_000), 100)
    }
}
