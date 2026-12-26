import XCTest
@testable import Muscu37
import HealthKit
import UIKit

final class AdviceTests: XCTestCase {
    private func e(_ kg: Double, _ res: String, _ feel: Int?) -> Entry {
        Entry(ex: "rowing", fmt: "37", kg: kg, ok: res == "ok", res: res, feel: feel)
    }

    func testNoIncreaseAfterASingleEasySession() {
        let h = [(date: "2026-12-07", e: e(25, "ok", 1))]
        XCTAssertNil(Store.advise(ex: "rowing", fmt: "37", history: h))
    }

    func testIncreaseAfterThreeEasySessionsOverTwoWeeks() {
        let h = [(date: "2026-11-23", e: e(25, "ok", 2)), (date: "2026-11-30", e: e(25, "ok", 1)),
                 (date: "2026-12-03", e: e(25, "ok", 1)), (date: "2026-12-07", e: e(25, "ok", 1))]
        let a = Store.advise(ex: "rowing", fmt: "37", history: h)
        XCTAssertEqual(a?.to, 27.5)
    }

    func testThreeEasySessionsTooCloseTogetherKeepTheLoad() {
        let h = [(date: "2026-12-03", e: e(25, "ok", 1)), (date: "2026-12-05", e: e(25, "ok", 1)),
                 (date: "2026-12-07", e: e(25, "ok", 1))]
        XCTAssertNil(Store.advise(ex: "rowing", fmt: "37", history: h))
    }

    func testTooEasyOnceIncreasesRightAway() {
        let h = [(date: "2026-12-07", e: e(25, "ok", 0))]
        XCTAssertEqual(Store.advise(ex: "rowing", fmt: "37", history: h)?.to, 27.5)
    }

    func testTwoVeryHardOrPartialSessionsDecrease() {
        let h = [(date: "2026-12-03", e: e(25, "part", 3)), (date: "2026-12-07", e: e(25, "ok", 4))]
        let a = Store.advise(ex: "rowing", fmt: "37", history: h)
        XCTAssertNotNil(a)
        XCTAssertLessThan(a?.to ?? 99, 25)
    }

    func testSkippedSessionsAreIgnored() {
        let h = [(date: "2026-12-07", e: e(25, "skip", nil))]
        XCTAssertNil(Store.advise(ex: "rowing", fmt: "37", history: h))
    }
}

final class RewardsTests: XCTestCase {
    func testStepXP() {
        XCTAssertEqual(Rewards.stepXP(["ok", "ok"]), 40)
        XCTAssertEqual(Rewards.stepXP(["ok", "part"]), 20)
        XCTAssertEqual(Rewards.stepXP(["ok", "skip"]), 20)
        XCTAssertEqual(Rewards.stepXP(["skip"]), 0)
    }

    func testRecordsAndLevels() {
        let l1 = LogItem(id: "2026-12-01-lun", date: "2026-12-01", day: "lun", week: "A",
                         entries: [Entry(ex: "rowing", fmt: "37", kg: 25, ok: true, step: 0, res: "ok")])
        let l2 = LogItem(id: "2026-12-08-lun", date: "2026-12-08", day: "lun", week: "A",
                         entries: [Entry(ex: "rowing", fmt: "37", kg: 27.5, ok: true, step: 0, res: "ok")])
        let p = Rewards.compute([l1, l2])
        XCTAssertEqual(p.records, 1)
        XCTAssertEqual(p.xp, 40 + 40 + 30)
        XCTAssertEqual(p.level, 1, "niveau 2 à 333 XP")
        XCTAssertEqual(Ranks.rank(forLevel: 1), 1)
        XCTAssertEqual(Ranks.rank(forLevel: 10), 4)
        XCTAssertEqual(Ranks.rank(forLevel: 100), 10)
    }

    func testOnlyDefaultSkinIsUnlockedAtStart() {
        let p = Rewards.compute([])
        XCTAssertTrue(Skins.unlocked("acier", p))
        XCTAssertFalse(Skins.unlocked("aurore", p))
    }
}

final class SoundTests: XCTestCase {
    func testRepeatedWavHasConsistentHeader() throws {
        var w = Data("RIFF".utf8) + Data(count: 4) + Data("WAVEfmt ".utf8) + Data(count: 20) + Data("data".utf8) + Data(count: 4)
        w.append(Data(repeating: 7, count: 100))
        let out = try XCTUnwrap(SoundKit.repeatPCM(w, 3))
        let size = out.subdata(in: 40..<44).withUnsafeBytes { $0.load(as: UInt32.self) }
        XCTAssertEqual(Int(size), out.count - 44)
        XCTAssertEqual(out.count, 44 + 300 + 2 * (Int(22050 * 0.15) * 2))   // silence aligné sur des échantillons 16 bits
    }
}

final class ProgramDataTests: XCTestCase {
    func testDecodingSanitizesBlocks() throws {
        let json = #"{"kind":"k37","ex":["squat","<x>","legExt","rdl"],"sets":99,"rest":1,"week":"Z"}"#
        let b = try JSONDecoder().decode(Block.self, from: Data(json.utf8))
        XCTAssertEqual(b.ex, ["squat", "legExt"])
        XCTAssertEqual(b.sets, 10)
        XCTAssertEqual(b.rest, 10)
        XCTAssertNil(b.week)
    }

    func testDraftBecomesLogWithResultsSwapsAndFeelings() {
        let s = Store()
        s.data = DataFile()
        // Séance construite pour le test (indépendante du programme de départ)
        let day = Day(id: "lun", name: "Lundi", short: "Lun", title: "Haut 1", upper: true, plan: [
            Block(kind: .heavy, ex: ["devInc", "pouHaut"]), Block(kind: .k37, ex: ["devMach", "rowing"])])
        var d = Draft()
        d.res["devMach|37"] = ExRes(state: "ok", feel: 1)
        d.res["rowing|37"] = ExRes(state: "skip", why: "Machine prise")
        d.swap["devMach"] = "devInc"
        d.kg["devMach|37"] = 30
        let log = s.buildLog(day: day, week: "A", d)
        XCTAssertEqual(log.entries.count, 2)
        XCTAssertEqual(log.entries.first?.ex, "devInc")
        XCTAssertEqual(log.entries.first?.kg, 30)
        XCTAssertEqual(log.entries.first?.feel, 1)
        XCTAssertEqual(log.entries.last?.res, "skip")
        XCTAssertEqual(log.entries.first?.step, 1)
    }

    /// Durée estimée : l'échauffement conseillé (5 min) seulement si la séance en aura un (pas pour un vélo seul)
    func testDureeEstimeeAvecEchauffementConseille() {
        let force = Day(id: "lun", name: "Lundi", short: "Lun", title: "Haut 1", upper: true, plan: [Block(kind: .heavy, ex: ["devInc"])])
        let velo = Day(id: "mar", name: "Mardi", short: "Mar", title: "Haut 1", upper: true, plan: [Block(kind: .cardio, ex: ["velo"])])
        XCTAssertEqual(P.dayMinutes(velo, week: "A"), Int((P.minutes(velo.plan[0]) + 1).rounded()))
        XCTAssertEqual(P.dayMinutes(force, week: "A"), Int((P.minutes(force.plan[0]) + 1 + (Prefs.warmup ? 5 : 0)).rounded()))
    }

    /// Échauffement noté à partir de 3 min (morceaux additionnés, ex. coach fermé puis repris) ; avant, compté comme sauté
    func testEchauffementNoteSeulementApresTroisMinutes() {
        let s = Store()
        s.data = DataFile()
        let day = Day(id: "lun", name: "Lundi", short: "Lun", title: "Haut 1", upper: true, plan: [Block(kind: .k37, ex: ["devMach"])])
        let t = Date()
        func warm(_ a: Double, _ b: Double) -> TimeMark { TimeMark(b: 0, x: "", l: "", w: false, warm: true, s: t.addingTimeInterval(a), e: t.addingTimeInterval(b)) }
        var d = Draft()
        d.times = [warm(0, 179)]
        XCTAssertNil(s.buildLog(day: day, week: "A", d).warm, "Moins de 3 min : sauté")
        d.times = [warm(0, 120), warm(200, 300)]
        XCTAssertEqual(s.buildLog(day: day, week: "A", d).warm, 220)
    }

    /// « Nouveau record ! » en fin d'étape : charge réussie plus lourde que toutes les précédentes (même règle que Rewards)
    func testNouveauRecordDansLEtape() {
        let s = Store()
        s.data = DataFile()
        s.data.logs = [LogItem(id: "a", date: "2026-12-01", day: "lun", week: "A", entries: [Entry(ex: "devMach", fmt: "37", kg: 40, ok: true, res: "ok")])]
        let b = Block(kind: .k37, ex: ["devMach"])
        var d = Draft()
        d.kg["devMach|37"] = 42.5
        XCTAssertEqual(s.newRecords(b, fmt: "37", d).count, 1)
        d.kg["devMach|37"] = 40
        XCTAssertTrue(s.newRecords(b, fmt: "37", d).isEmpty, "Égaler n'est pas battre")
        d.kg["devMach|37"] = 50
        d.res["devMach|37"] = ExRes(state: "part")
        XCTAssertTrue(s.newRecords(b, fmt: "37", d).isEmpty, "En partie : pas de record")
        XCTAssertEqual(Banner.step(0, xp: 50, reason: nil, records: ["Développé"]).title, L("Nouveau record !"))
    }

    /// Records du vélo : calories et distance, contre les vélos de même type et même durée prévue
    func testRecordsDuVelo() {
        let s = Store()
        s.data = DataFile()
        var e = Entry(ex: "velo", fmt: "cardio", kg: 0, ok: true, res: "ok")
        e.kcal = 250
        e.km = 8
        s.data.logs = [LogItem(id: "a", date: "2026-12-01", day: "x", week: "A", entries: [e])]
        var b = Block(kind: .cardio, ex: ["velo"])
        b.reps = "20"  // même durée prévue que le vélo du journal (20 min par défaut)
        var d = Draft()
        d.res["velo|cardio"] = ExRes(state: "ok", kcal: 300, km: 8)
        XCTAssertEqual(s.newRecords(b, fmt: "cardio", d), [P.name("velo") + " · 300 kcal"], "Calories battues, distance seulement égalée")
        d.res["velo|cardioF"] = ExRes(state: "ok", kcal: 999)
        XCTAssertTrue(s.newRecords(b, fmt: "cardioF", d).isEmpty, "Fractionné : pas comparé au tranquille")
        // XP : le 2e vélo plus long en distance rapporte un record
        var e2 = e
        e2.km = 9
        s.data.logs.append(LogItem(id: "b", date: "2026-12-03", day: "x", week: "A", entries: [e2]))
        XCTAssertEqual(Rewards.compute(s.data.logs).records, 1)
    }

    /// Copies automatiques : la date se relit depuis le nom, et un autre fichier du dossier est ignoré
    func testNomDesCopies() {
        let d = Sauvegarde.date(URL(fileURLWithPath: "/x/Muscu37-sauvegarde-2026-12-20-101500.json"))
        XCTAssertEqual(d.map { Calendar(identifier: .gregorian).component(.minute, from: $0) }, 15)
        XCTAssertNil(Sauvegarde.date(URL(fileURLWithPath: "/x/notes.json")))
    }

    /// Récap du dimanche : prochain dimanche 19 h, texte de la semaine sans les parties vides
    func testRecapDuDimanche() {
        let cal = Series.calendrier
        let samedi = cal.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 10))!
        let fire = RecapDimanche.next(samedi)!
        XCTAssertEqual(cal.component(.weekday, from: fire), 1)
        XCTAssertEqual(cal.component(.hour, from: fire), 19)
        let l = LogItem(id: "a", date: "2026-12-16", day: "x", week: "A", entries: [Entry(ex: "devMach", fmt: "37", kg: 40, ok: true, res: "ok")])
        let t = RecapDimanche.body(logs: [l], prevues: 4, serie: 3, day: fire)
        let (a, b, n) = (1, 4, 3)
        XCTAssertEqual(t, String(localized: "\(a)/\(b) séances") + " · " + String(localized: "flamme de \(n) jours"))
    }

    /// Le vélo garde l'heure de fin réelle de son étape (pour Santé)
    func testTimingGardeLaFinReelle() {
        let t = Date()
        let m = TimeMark(b: 2, x: "velo", l: "", w: true, warm: false, s: t, e: t.addingTimeInterval(600))
        XCTAssertEqual(Store.timing([m]).first?.end, t.addingTimeInterval(600))
    }

    func testRelanceMessageHasGreetingAndNoPlaceholder() {
        let m = Relances.message(tone: "coach", name: "", seance: "Haut 1", seed: 12345)
        XCTAssertNotNil(m)
        XCTAssertFalse(m?.contains("{") ?? true)
    }

    // MARK: v2.1 : reprise après une pause, séances interrompues, chronos

    func testDetrainPercentageRule() {
        XCTAssertNil(Store.detrainPct(days: 13))
        XCTAssertEqual(Store.detrainPct(days: 14), 10)      // minimum 10 %
        XCTAssertEqual(Store.detrainPct(days: 42), 12)      // 6 semaines → 12 %
        XCTAssertEqual(Store.detrainPct(days: 70), 20)      // 10 semaines → 20 %
        XCTAssertEqual(Store.detrainPct(days: 400), 40)     // plafond 40 %
    }

    func testInterruptedSetsBecomePartialResults() {
        let b = Block(kind: .k37, ex: ["devMach"])
        let now = Date()
        func m(_ l: String) -> TimeMark { TimeMark(b: 0, x: "devMach", l: l, w: true, warm: false, s: now, e: now) }
        let marks = [m("3 a"), m("4 a"), m("5 a"), m("6 a"), m("7 a"), m("3 a"), m("4 a")]
        let r = Store.partial(marks, block: 0, ex: "devMach", b: b)
        XCTAssertEqual(r?.state, "part")
        XCTAssertEqual(r?.last, [7, 4])
        let open = TimeMark(b: 0, x: "devMach", l: "5 a", w: true, warm: false, s: now, e: nil)
        XCTAssertEqual(Store.partial(marks + [open], block: 0, ex: "devMach", b: b)?.last, [7, 4])
        let warm = TimeMark(b: 0, x: "devMach", l: "8", w: true, warm: true, s: now, e: now)
        XCTAssertNil(Store.partial([warm], block: 0, ex: "devMach", b: b))
    }

    func testClassicPartialCountsSets() {
        let b = Block(kind: .classic, ex: ["shrugs"], sets: 3)
        let now = Date()
        let marks = (0..<2).map { _ in TimeMark(b: 0, x: "shrugs", l: "x", w: true, warm: false, s: now, e: now) }
        XCTAssertEqual(Store.partial(marks, block: 0, ex: "shrugs", b: b)?.last, [2])
        let full = (0..<3).map { _ in TimeMark(b: 0, x: "shrugs", l: "x", w: true, warm: false, s: now, e: now) }
        XCTAssertEqual(Store.partial(full, block: 0, ex: "shrugs", b: b)?.state, "ok")
    }

    func testTimingPerStep() {
        let t0 = Date(timeIntervalSince1970: 1_000)
        let marks = [
            TimeMark(b: 1, x: "a", l: "", w: true, warm: false, s: t0, e: t0.addingTimeInterval(40)),
            TimeMark(b: 1, x: "", l: "", w: false, warm: false, s: t0.addingTimeInterval(40), e: t0.addingTimeInterval(130)),
            TimeMark(b: 1, x: "a", l: "", w: true, warm: false, s: t0.addingTimeInterval(130), e: t0.addingTimeInterval(180)),
            TimeMark(b: 0, x: "w", l: "", w: true, warm: true, s: t0, e: t0.addingTimeInterval(10))
        ]
        let t = Store.timing(marks)
        XCTAssertEqual(t.count, 1)
        XCTAssertEqual(t[0].total, 180)
        XCTAssertEqual(t[0].work, [40, 50])
        XCTAssertEqual(t[0].rest, [90])
    }

    func testWarmupIsAFreeTimerWithTips() {
        let s = P.warmup(region: "bas")
        XCTAssertEqual(s.count, 1, "Un seul chrono, pas de séries imposées")
        XCTAssertTrue(s[0].warm && !s[0].work)
        XCTAssertEqual(s[0].secs, 3600, "Chrono qui monte, arrêté seul au bout d'une heure")
        let tips = P.warmupTips(region: "bas", exercises: ["squat", "legCurl", "presse"], first: "squat", kg: 100)
        XCTAssertLessThanOrEqual(tips.count, 3, "3 conseils au plus")
        XCTAssertTrue(tips.last?.contains("50") == true && tips.last?.contains("70") == true, "Charges d'approche conseillées (~50 % et ~70 %)")
        // Haut du corps centré pectoraux : le premier conseil chauffe les pectoraux
        let up = P.warmupTips(region: "haut", exercises: ["devInc", "devMach", "poulPecs", "triceps"], first: "devInc", kg: 20)
        XCTAssertEqual(up.first, String(localized: "Pompes inclinées, 1 × 10"))
        XCTAssertEqual(up.count, 3)
        // Étape de Force : une montée progressive en plus des deux autres conseils (40, 60 puis 80 % de la charge)
        let force = P.warmupTips(region: "bas", exercises: ["squat"], first: "squat", kg: 100, force: [(ex: "squat", kg: 100)])
        XCTAssertGreaterThan(force.count, 1)
        for c in ["40", "60", "80"] { XCTAssertTrue(force.last?.contains(c) == true, c) }
    }

    func testWarmupOncePerBodyPart() {
        // Haut : toutes les étapes du lundi sont « haut »
        let upper = P.defaultDays[0], lower = P.defaultDays[1]
        let ru = upper.blocks("A").map { P.region($0, dayUpper: upper.upper) }
        XCTAssertEqual(ru.first, "haut")
        XCTAssertFalse(ru.contains("bas"))
        // Une étape d'abdos seule ne demande pas d'échauffement
        XCTAssertNil(P.region(Block(kind: .classic, ex: ["poulAbdos", "releves"]), dayUpper: true))
        // Séance du bas : épaules et triceps d'abord (échauffement du haut), puis les jambes (échauffement du bas)
        let rl = lower.blocks("A").compactMap { P.region($0, dayUpper: lower.upper) }
        XCTAssertEqual(rl.first, "haut")
        XCTAssertEqual(rl.dropFirst().first, "bas", "Le super squat déclenche l'échauffement du bas")
        // Séance mixte : le haut puis le bas
        XCTAssertEqual(P.region(Block(kind: .k37, ex: ["legExt", "legCurl"]), dayUpper: true), "bas")
        XCTAssertEqual(P.region(Block(kind: .k37, ex: ["biceps", "triceps"]), dayUpper: false), "haut")
    }

    func testCountdownSoundIsFiveSecondsPlusFinal() throws {
        let out = try XCTUnwrap(SoundKit.countdownPCM(final: nil))
        XCTAssertEqual(out.count, 44 + 5 * 22050 * 2)
    }
}

/// Règle « validée trop vite » : enregistrée, mais sans XP
final class FastStepTests: XCTestCase {
    func testFastStepGivesNoXPNorRecord() {
        let l1 = LogItem(id: "2026-12-01-lun", date: "2026-12-01", day: "lun", week: "A",
                         entries: [Entry(ex: "rowing", fmt: "37", kg: 25, ok: true, step: 0, res: "ok")])
        let l2 = LogItem(id: "2026-12-08-lun", date: "2026-12-08", day: "lun", week: "A",
                         entries: [Entry(ex: "rowing", fmt: "37", kg: 30, ok: true, step: 0, res: "ok", fast: true)])
        let p = Rewards.compute([l1, l2])
        XCTAssertEqual(p.xp, 40)
        XCTAssertEqual(p.records, 0)
    }

    func testTooFastComparesTimedSetsWithPlannedTime() {
        let b = P.defaultDays[0].plan[1]
        let planned = Store.plannedSecs(b, fmt: "37")
        XCTAssertGreaterThan(planned, 60)
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        func mark(_ secs: Double) -> TimeMark { TimeMark(b: 1, x: "devMach", l: "3", w: true, warm: false, s: t0, e: t0.addingTimeInterval(secs)) }
        XCTAssertTrue(Store.tooFast([mark(planned * 0.2)], block: 1, b: b, fmt: "37", now: t0))
        XCTAssertFalse(Store.tooFast([mark(planned * 0.7)], block: 1, b: b, fmt: "37", now: t0))
        // Cochée à la main sans coach : aucun chrono, donc pas d'XP
        XCTAssertTrue(Store.tooFast([], block: 1, b: b, fmt: "37"))
        // Les séries d'une autre étape ne comptent pas
        XCTAssertTrue(Store.tooFast([TimeMark(b: 2, x: "x", l: "3", w: true, warm: false, s: t0, e: t0.addingTimeInterval(planned))], block: 1, b: b, fmt: "37", now: t0))
    }

    /// Programme modifié avant la 2.16.1 : ses séances prennent leur nouveau nom, sans perdre ses étapes
    func testAnciensNomsDeSeances() {
        let s = Store.shared, avant = s.data.program
        defer { s.data.program = avant; s.applyProgram() }
        s.data.program = P.defaultDays.map { var d = $0; d.title = "Haut A"; d.plan = Array(d.plan.prefix(2)); return d }
        s.applyProgram()
        XCTAssertEqual(P.days.map(\.title), ["Haut 1", "Bas 1", "Haut 2", "Bas 2"])
        XCTAssertEqual(P.days[0].plan.count, 2)
    }
}
