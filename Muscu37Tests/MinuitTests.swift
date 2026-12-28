import XCTest
@testable import Muscu37

/// Séance qui passe minuit (cardio au jour réel, flamme en sursis), programme modifié pendant la séance, date de la pesée d'avant.
final class MinuitTests: XCTestCase {
    private let cal = Series.calendrier
    /// Instant local : jour « aaaa-mm-jj », heure et minute
    private func instant(_ j: String, _ h: Int, _ m: Int) -> Date { cal.date(bySettingHour: h, minute: m, second: 0, of: D.date(j))! }
    private func velo(_ date: String, fin: Date?) -> LogItem {
        var l = LogItem(id: date + "-jeu", date: date, day: "jeu", week: "B", entries: [Entry(ex: "velo", fmt: "cardioF", kg: 0, ok: true, step: 5, res: "ok")])
        if let fin { l.timing = [BlockTiming(step: 5, total: 1200, work: [], rest: [], end: fin)] }
        return l
    }
    private func seance(_ date: String) -> LogItem {
        LogItem(id: date, date: date, day: "x", week: "A", entries: [Entry(ex: "rowing", fmt: "37", kg: 25, ok: true, step: 0, res: "ok")])
    }

    /// Cas réel : séance commencée dimanche 27, vélo de 0 h 37 à 0 h 57 lundi 28
    func testVeloApresMinuitCompteLundi() {
        let l = velo("2026-12-27", fin: instant("2026-12-28", 0, 57))
        let lundi = instant("2026-12-28", 3, 0), dimanche = instant("2026-12-27", 23, 0)
        XCTAssertEqual(Series.cardioApp([l], now: lundi, cal: cal).fractionne, 20)
        XCTAssertEqual(Series.cardioApp([l], now: dimanche, cal: cal).fractionne, 0, "compté une seule fois")
        XCTAssertEqual(Series.cardioApp([velo("2026-12-27", fin: nil)], now: dimanche, cal: cal).fractionne, 20, "sans chrono : le jour de la séance")
    }

    func testFlammeEnSursisPendantLaSeance() {
        // Cas réel : séances du 20 et du 22, il en faut une d'ici le 27 ; commencée le 27, finie le 28 à 1 h
        let logs = [seance("2026-12-20"), seance("2026-12-22")]
        func serie(_ l: [LogItem], _ now: Date) -> Serie { Series.compute(l, now: now, prevues: { $0.entries.count }, cal: cal) }
        let hier = serie(logs, instant("2026-12-27", 23, 45)), apres = serie(logs, instant("2026-12-28", 0, 12))
        XCTAssertEqual(hier.etat, .normale)
        XCTAssertEqual(apres.etat, .faible, "sans la séance ouverte : en danger")
        let s = Series.sursis(hier: hier, maintenant: apres)
        XCTAssertTrue(s.enSursis)
        XCTAssertEqual(s.jours, hier.jours)
        // Enregistrée après minuit mais datée du 27 : une séance normale, pas un rattrapage
        let finie = serie(logs + [seance("2026-12-27")], instant("2026-12-28", 1, 0))
        XCTAssertEqual(finie.etat, .normale)
        XCTAssertFalse(finie.frise.contains(.rattrapage))
        XCTAssertEqual(finie.jours, 9)
        XCTAssertEqual(finie.echeance, D.date("2026-12-29"), "la séance du 22 sort des 7 jours")
        XCTAssertEqual(finie.manque, 1, "après un rattrapage, il en faudrait 2")
        XCTAssertNil(SerieFete.entre(hier, finie), "ni « sauvée » ni « rallumée » : la flamme n'était pas en danger dimanche")
        XCTAssertFalse(Series.sursis(hier: hier, maintenant: finie).enSursis, "rien à protéger")
    }

    /// La flamme « avant la séance » se lit la veille quand la séance a passé minuit
    @MainActor func testFlammeAvantUneSeanceQuiPasseMinuit() {
        let s = Store(), logs = s.data.logs, horloge = s.maintenant
        defer { s.data.logs = logs; s.maintenant = horloge }
        var l = seance("2026-12-27")
        l.start = instant("2026-12-27", 23, 45); l.end = instant("2026-12-28", 1, 0)
        s.data.logs = [seance("2026-12-20"), seance("2026-12-22"), l]
        s.maintenant = { self.instant("2026-12-28", 1, 0) }
        XCTAssertEqual(s.serieAvant(l).etat, .normale)
        l.end = instant("2026-12-27", 23, 59)
        XCTAssertEqual(s.serieAvant(l).etat, .faible, "finie la veille : comparaison à l'heure actuelle, comme avant")
    }

    @MainActor func testModifierGardeLesSeriesDeLEtape() throws {
        let s = Store(), day = P.day("lun"), week = "A", etapes = day.blocks(week)
        defer { s.resetProgram(); s.clearDraft(day.id, week) }
        XCTAssertGreaterThan(etapes.count, 2)
        var d = Draft()
        d.started = Date()
        d.times = [TimeMark(b: 0, x: etapes[0].ex[0], l: "", w: true, warm: false, s: Date(), e: Date()),
                   TimeMark(b: 2, x: etapes[2].ex[0], l: "", w: true, warm: false, s: Date(), e: Date())]
        d.rewarded = [0, 2]
        s.setDraft(d, day.id, week)
        var days = s.program
        let i = try XCTUnwrap(days.firstIndex { $0.id == day.id })
        days[i].plan.removeAll { $0.id == etapes[1].id }
        s.enregistrerProgramme(days, usine: false)
        XCTAssertEqual(s.draft(day.id, week).times.map(\.b), [0, 1], "l'ancienne étape 3 est devenue la 2")
        XCTAssertEqual(s.draft(day.id, week).rewarded, [0, 1])
    }

    /// Coach réduit pendant « Modifier » : il se ferme, rien ne part à la mauvaise étape
    @MainActor func testModifierFermeLeCoachReduit() throws {
        let s = Store.shared, garde = s.data, e = CoachEngine.shared
        defer { if e.active { e.quit() }; s.data = garde; s.applyProgram(); s.save() }
        s.data = DataFile(); s.applyProgram()
        e.start(day: "lun", week: "A", block: 2, warm: false)
        e.minimized = true
        s.enregistrerProgramme(s.program, usine: false)
        XCTAssertTrue(e.active, "rien n'a changé : le coach continue")
        var days = s.program
        let i = try XCTUnwrap(days.firstIndex { $0.id == "lun" })
        days[i].plan.remove(at: 0)
        s.enregistrerProgramme(days, usine: false)
        XCTAssertFalse(e.active)
        XCTAssertTrue(s.draft("lun", "A").times.allSatisfy { $0.b == 1 }, "l'étape 3 est devenue la 2")
    }

    @MainActor func testPasDeGlaconPendantLeSursis() {
        var x = Serie()
        XCTAssertEqual(Store().peutAcheterGlacon(richesse, x), true)
        x.enSursis = true
        XCTAssertFalse(Store().peutAcheterGlacon(richesse, x))
    }
    private var richesse: Progression { var p = Progression(); p.xp = 5_000; return p }

    func testPlacesDesEtapes() {
        let a = Block(kind: .k37, ex: ["rowing"]), b = Block(kind: .k37, ex: ["biceps"]), c = Block(kind: .k37, ex: ["triceps"])
        XCTAssertEqual(Store.places([a, b, c], [c, a]), [0: 1, 2: 0])
        XCTAssertEqual(Store.places([a, b], [Block(kind: .k37, ex: ["biceps"]), a]), [0: 1, 1: 0], "autre identifiant : retrouvée par ses exercices")
    }

    func testDateDeLaPeseeDAvant() {
        func p(_ lundi: String, _ kg: Double, _ d: String, _ f: String) -> WeekPoint { WeekPoint(date: Series.lundi(D.date(lundi), cal), kg: kg, debut: D.date(d), fin: D.date(f)) }
        let sept = p("2026-09-07", 80, "2026-09-08", "2026-09-08"), nov = p("2026-11-02", 80.3, "2026-11-05", "2026-11-06"), suivante = p("2026-11-09", 80.1, "2026-11-10", "2026-11-10")
        let ancien = Store.ecartPoids([sept, nov], now: D.date("2026-12-28"), cal: cal) ?? ""
        XCTAssertFalse(ancien.contains(L(" kg vs semaine précédente")))
        XCTAssertTrue(ancien.contains(D.date("2026-09-08").formatted(.dateTime.day().month(.abbreviated))), ancien)
        XCTAssertTrue(ancien.contains("5") && ancien.contains("6"), "jours de la dernière pesée : " + ancien)
        XCTAssertEqual(Store.ecartPoids([nov, suivante], now: D.date("2026-11-11"), cal: cal), nf(-0.2) + L(" kg vs semaine précédente"))
        XCTAssertNil(Store.ecartPoids([suivante], now: D.date("2026-11-11"), cal: cal), "première pesée de la semaine en cours")
        XCTAssertNil(Store.ecartPoids([], cal: cal))
    }
}
