import XCTest
@testable import Muscu37

/// Étape cardio : vélo en fin de Haut 1 (allure tranquille) et Haut 2 (fractionné), minuteurs, volume, validation, minutes.
final class CardioTests: XCTestCase {
    private func entry(_ ex: String, step: Int, fmt: String = "37", res: String = "ok") -> Entry {
        Entry(ex: ex, fmt: fmt, kg: P.cardioEx.contains(ex) ? 0 : 20, ok: res == "ok", step: step, res: res)
    }

    func testVeloEnFinDeSeanceDuHaut() {
        let lun = P.defaultDays.first { $0.id == "lun" }!, jeu = P.defaultDays.first { $0.id == "jeu" }!
        XCTAssertEqual(lun.plan.last?.kind, .cardio)
        XCTAssertEqual(lun.plan.last?.fractionne, false, "Haut 1 : allure tranquille")
        XCTAssertEqual(jeu.plan.last?.fractionne, true, "Haut 2 : fractionné")
        for d in P.defaultDays where !d.upper { XCTAssertFalse(d.plan.contains { $0.kind == .cardio }, "pas de cardio en séance du bas") }
    }

    func testMinuteursDuCardio() {
        let t = P.steps(P.cardio(fractionne: false), fmt: "cardio")
        XCTAssertEqual(t.map(\.secs), [1200], "une seule page : la fin du minuteur valide l'étape")
        XCTAssertFalse(t.contains(where: \.work))
        let f = P.steps(P.cardio(fractionne: true), fmt: "cardioF")
        let timers = f.filter { !$0.work }.map(\.secs)
        XCTAssertEqual(timers, [240] + Array(repeating: 60, count: 12) + [240], "4 min, 6 × (1 fort, 1 facile), 4 min")
        XCTAssertEqual(timers.reduce(0, +), 20 * 60)
        XCTAssertEqual(P.fmt(P.cardio(fractionne: true), upper: true, week: "A"), "cardioF")
        // Chaque morceau a sa case dans la barre ; seules les minutes fortes sont marquées
        XCTAssertTrue(f.filter { !$0.work }.allSatisfy(\.isSegment))
        XCTAssertEqual(f.map(\.hard), [false] + Array(repeating: [true, false], count: 6).flatMap { $0 } + [false])
    }

    func testDureeEtRepetitionsReglables() {
        var b = P.cardio(fractionne: false); b.reps = "40"
        XCTAssertEqual(P.steps(b, fmt: "cardio").map(\.secs), [2400])
        var f = P.cardio(fractionne: true); f.sets = 8
        let s = P.steps(f, fmt: "cardioF")
        XCTAssertEqual(s.count, 2 + 16)
        XCTAssertEqual(s.map(\.secs).reduce(0, +), Int(P.minutes(f)) * 60, "4 + 8 × 2 + 4 = 24 min")
        XCTAssertEqual(P.cardio(fractionne: true).intervals, 6, "réglage d'origine : 6 répétitions")
    }

    func testDonneesDuVeloGardees() throws {
        var e = entry("velo", step: 5, fmt: "cardioF")
        e.kcal = 250; e.resist = [8, 4]; e.mins = 22; e.km = 7.5
        let back = try JSONDecoder().decode(Entry.self, from: JSONEncoder().encode(e))
        XCTAssertEqual(back.kcal, 250)
        XCTAssertEqual(back.resist, [8, 4])
        XCTAssertEqual(back.mins, 22)
        XCTAssertEqual(back.km, 7.5)
    }

    func testMinutesDuVeloComptees() {
        let l = { (e: Entry) in LogItem(id: "x", date: "2026-12-14", day: "lun", week: "A", entries: [e]) }
        var e = entry("velo", step: 5, fmt: "cardio")
        XCTAssertEqual(Series.minutes(e, in: l(e)), 20, "fait avec le coach : la durée prévue")
        e.fast = true
        XCTAssertEqual(Series.minutes(e, in: l(e)), 0, "validé trop vite : ne compte pas")
        e.mins = 25
        XCTAssertEqual(Series.minutes(e, in: l(e)), 25, "minutes notées à la main : elles comptent")
        e.res = "skip"
        XCTAssertEqual(Series.minutes(e, in: l(e)), 0)
        XCTAssertEqual(Series.minutes(entry("rowing", step: 0), in: l(e)), 0, "la musculation n'est pas du cardio")
    }

    func testCardioSansVolumeNiEchauffement() {
        let b = P.cardio(fractionne: false)
        XCTAssertEqual(Volume.sets(b), 0)
        XCTAssertNil(P.region(b, dayUpper: true), "le vélo de fin de séance ne déclenche pas d'échauffement du bas")
        let jours = [Day(id: "x", name: "X", short: "X", title: "X", upper: true, plan: [b])]
        XCTAssertEqual(Volume.weekly(jours, week: "A").first { $0.muscle == "quad" }?.sets, 0)
    }

    func testCardioBonusAvantRegulierPuisCompte() {
        // 4 étapes prévues dont le cardio ; 1 étape de musculation faite + le cardio
        let l = LogItem(id: "a", date: "2027-01-04", day: "x", week: "A",
                        entries: [entry("rowing", step: 0), entry("rowing", step: 1, res: "skip"), entry("rowing", step: 2, res: "skip"),
                                  entry("velo", step: 3, fmt: "cardio")])
        let prevues: (LogItem) -> Int = { _ in 4 }
        XCTAssertTrue(Series.valide(l, prevues: prevues, cardioCompte: true), "à partir de Régulier : 2 étapes sur 4")
        XCTAssertFalse(Series.valide(l, prevues: prevues, cardioCompte: false), "avant Régulier : 1 étape sur 3, le cardio est un bonus")
        // Avant Régulier, sauter le cardio n'empêche pas une séance valide
        let m = LogItem(id: "b", date: "2027-01-05", day: "x", week: "A",
                        entries: [entry("rowing", step: 0), entry("rowing", step: 1), entry("rowing", step: 2, res: "skip"),
                                  entry("velo", step: 3, fmt: "cardio", res: "skip")])
        XCTAssertTrue(Series.valide(m, prevues: prevues, cardioCompte: false))
    }

    func testRegulierAtteintSelonLXPDesEtapes() {
        // 1 séance par jour de 8 étapes (320 XP), plafond 1000 par semaine : 1966 XP (Régulier, niveau 7) atteints
        // pendant la 2e semaine, après sa 4e séance (1000 + 960 avant elle, 1000 + 1000 après)
        var logs: [LogItem] = []
        let cal = Series.calendrier
        let lundi = D.date("2027-01-04")
        for j in 0..<28 {
            let d = D.string(cal.date(byAdding: .day, value: j, to: lundi)!)
            logs.append(LogItem(id: d, date: d, day: "x", week: "A", entries: (0..<8).map { entry("rowing", step: $0) }))
        }
        let apres = Series.apresRegulier(logs, prevues: { $0.entries.count }, cal: cal)
        XCTAssertFalse(apres.contains("2027-01-14"), "4e séance de la 2e semaine : 1960 XP avant elle")
        XCTAssertTrue(apres.contains("2027-01-15"), "5e séance de la 2e semaine : Régulier atteint")
        XCTAssertFalse(apres.contains("2027-01-04"))
    }

    func testMinutesDeCardioDeLApp() {
        let cal = Series.calendrier
        let now = D.date("2027-01-07")
        let logs = [
            LogItem(id: "a", date: "2027-01-04", day: "lun", week: "A", entries: [entry("velo", step: 5, fmt: "cardio")]),
            LogItem(id: "b", date: "2027-01-07", day: "jeu", week: "A", entries: [entry("velo", step: 5, fmt: "cardioF")]),
            LogItem(id: "c", date: "2026-12-31", day: "jeu", week: "B", entries: [entry("velo", step: 5, fmt: "cardioF")])
        ]
        let m = Series.cardioApp(logs, now: now, cal: cal)
        XCTAssertEqual(m.tranquille, 20)
        XCTAssertEqual(m.fractionne, 20, "la semaine d'avant ne compte pas")
    }

    /// Bibliothèque : les deux vélos créent une étape de cardio du bon type ; un autre exercice reste une étape 3/7
    func testNouvelleEtapeVelo() {
        let t = P.newStep("velo", only: nil), f = P.newStep(P.veloF, only: "2026-12-21"), m = P.newStep("devInc", only: nil)
        XCTAssertEqual(t.kind, .cardio); XCTAssertFalse(t.fractionne); XCTAssertEqual(t.ex, ["velo"])
        XCTAssertEqual(f.kind, .cardio); XCTAssertTrue(f.fractionne); XCTAssertEqual(f.ex, ["velo"]); XCTAssertEqual(f.only, "2026-12-21")
        XCTAssertEqual(m.kind, .k37)
        XCTAssertEqual(P.minutes(f), 20, "6 répétitions : 4 + 12 + 4 min")
        XCTAssertNotEqual(P.name("velo", fmt: "cardio"), P.name("velo", fmt: "cardioF"))
        XCTAssertEqual(P.name("devInc", fmt: "37"), P.name("devInc"))
    }

    /// App fermée par iOS pendant le vélo : 1 h de musculation, vélo lancé, puis retour bien plus tard
    @MainActor private func veloLaisse(depuis: Double) throws -> (s: Store, day: Day, i: Int, fin: Date) {
        let s = Store(), day = P.day("lun"), i = try XCTUnwrap(day.blocks("A").firstIndex { $0.kind == .cardio })
        s.data = DataFile()
        let depart = Date().addingTimeInterval(-depuis * 3600)
        var d = Draft()
        d.started = depart.addingTimeInterval(-3600)
        d.res = ["rowing|37": ExRes(state: "ok")]
        d.times = [TimeMark(b: 0, x: "rowing", l: "3", w: true, warm: false, s: depart.addingTimeInterval(-60), e: depart.addingTimeInterval(-30), i: 0),
                   TimeMark(b: i, x: day.blocks("A")[i].ex[0], l: "", w: false, warm: false, s: depart, e: nil, i: 0)]
        d.touche = depart
        s.data.drafts[D.string(d.started!) + "lunA"] = d
        s.data.coach = CoachSave(date: D.string(depart), day: "lun", week: "A", block: i, at: 0, end: depart.addingTimeInterval(1200))
        return (s, day, i, depart.addingTimeInterval(1200))
    }

    /// 7 h, 24 h ou 48 h plus tard : fermée toute seule, avec les bonnes heures et 20 min de vélo
    @MainActor func testVeloOublieUnJourOuDeux() throws {
        for h in [7.0, 24, 48] {
            let v = try veloLaisse(depuis: h)
            v.s.closeStaleDrafts(save: false)
            let l = try XCTUnwrap(v.s.data.logs.last)
            XCTAssertEqual(l.auto, true)
            XCTAssertEqual(l.entries.first { $0.step == v.i }?.mins, 20)
            XCTAssertEqual(try XCTUnwrap(l.end).timeIntervalSince(v.fin), 0, accuracy: 1, "la séance finit avec le vélo")
            XCTAssertEqual(l.duree ?? 0, 4800, accuracy: 1)
            XCTAssertEqual(Sante.bikeIntervals(l).map(\.end), [l.end], "Santé : le vélo à son heure")
            XCTAssertEqual(v.s.data.summary, l.id, "résumé et Santé au retour")
            XCTAssertNil(v.s.openSession())
        }
    }

    /// 2 h plus tard, « Terminer et enregistrer » : l'absence ne compte ni dans le vélo ni dans les heures
    @MainActor func testVeloOublieDeuxHeures() throws {
        let v = try veloLaisse(depuis: 2)
        let l = try XCTUnwrap(v.s.finishSession(day: v.day, week: "A"))
        XCTAssertEqual(l.entries.first { $0.step == v.i }?.mins, 20)
        XCTAssertEqual(try XCTUnwrap(l.end).timeIntervalSince(v.fin), 0, accuracy: 1)
        XCTAssertNil(l.coupures)
        // En pause depuis 5 min quand l'app s'est fermée : 5 min pédalées
        let p = try veloLaisse(depuis: 24)
        p.s.data.coach?.paused = 900
        p.s.data.coach?.end = nil
        p.s.closeStaleDrafts(save: false)
        XCTAssertEqual(p.s.data.logs.last?.entries.first { $0.step == p.i }?.mins, 5)
        // Rouvert une première fois après 5 min, puis 3 min de plus avant la pause : 8 min, pas 13
        let q = try veloLaisse(depuis: 24), cle = try XCTUnwrap(q.s.data.drafts.keys.first), t = try XCTUnwrap(q.s.data.drafts[cle]?.times.last)
        q.s.data.drafts[cle]?.times[1].e = t.s.addingTimeInterval(300)
        q.s.data.drafts[cle]?.times.append(TimeMark(b: q.i, x: t.x, l: "", w: false, warm: false, s: t.s.addingTimeInterval(300), e: nil, i: 0))
        q.s.data.coach?.paused = 720
        q.s.data.coach?.end = nil
        q.s.closeStaleDrafts(save: false)
        XCTAssertEqual(q.s.data.logs.last?.entries.first { $0.step == q.i }?.mins, 8)
    }

    /// 2 h plus tard, une autre étape est lancée : le vélo oublié garde ses 20 min
    @MainActor func testVeloOubliePuisAutreEtape() throws {
        let e = CoachEngine.shared, garde = Store.shared.data, v = try veloLaisse(depuis: 2)
        defer { if e.active { e.quit() }; Store.shared.data = garde; Store.shared.save() }
        Store.shared.data = v.s.data
        e.start(day: "lun", week: "A", block: 1, at: 0)
        e.quit()
        let l = try XCTUnwrap(Store.shared.finishSession(day: v.day, week: "A"))
        XCTAssertEqual(l.entries.first { $0.step == v.i }?.mins, 20)
    }
}
