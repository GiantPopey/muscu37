import XCTest
import HealthKit
import UIKit
@testable import Muscu37

final class ProgramTests: XCTestCase {
    func testSuperset37HasFourCyclesAndThreeStationChanges() {
        let b = Block(kind: .k37, ex: ["devMach", "rowing"])
        let s = P.steps(b, fmt: "37")
        XCTAssertEqual(s.filter { $0.work }.count, 20)            // 4 cycles × 5 séries
        XCTAssertEqual(s.filter { !$0.work && $0.secs == 15 }.count, 16)
        XCTAssertEqual(s.filter { $0.label == L("Change de poste") }.count, 3)
        XCTAssertEqual(s.first?.label.hasPrefix("3 "), true)
        XCTAssertEqual(s.last?.label.hasPrefix("7 "), true)
    }

    /// Un côté à la fois : gauche puis droite sans repos, puis un vrai repos entre les séries
    func testUnCoteALaFois() {
        let s = P.steps(Block(kind: .k37, ex: ["poulFess"]), fmt: "37")
        XCTAssertEqual(s.filter { $0.work }.count, 20)            // 2 cycles × 5 × 2 côtés
        XCTAssertEqual(s.filter { $0.work }.map(\.cote), (0..<10).flatMap { _ in [Cote.gauche, .droite] })
        XCTAssertEqual(s.filter { !$0.work }.map(\.secs), [15, 15, 15, 15, 150, 15, 15, 15, 15])
        // Fentes : repos de plus en plus longs, 49 étapes de coach avec les mollets
        let f = P.steps(Block(kind: .k37, ex: ["fentesHack", "molletsSuperSquat"]), fmt: "37")
        XCTAssertEqual(f.filter { !$0.work }.prefix(4).map(\.secs), [15, 20, 25, 30])
        XCTAssertEqual(f.count, 49)
        // Classique : la série devient gauche, « Fait », droite ; pas de séries automatiques
        let c = P.steps(Block(kind: .classic, ex: ["facePull", "rotPoulieBasse"], sets: 3, reps: "12", rest: 60, sw: 15), fmt: "cl")
        XCTAssertEqual(c.filter { $0.work }.count, 9)
        XCTAssertEqual(c.filter { $0.cote != nil }.count, 6)
        XCTAssertTrue(c.allSatisfy { $0.reps == nil })
        XCTAssertNil(P.steps(Block(kind: .k37, ex: ["adduct"]), fmt: "37").first?.cote, "Adducteurs : les deux jambes ensemble")
    }

    func testHeavyFormatAlternatesBetweenWeeks() {
        let b = Block(kind: .heavy, ex: ["squat"])
        XCTAssertEqual(P.fmt(b, upper: true, week: "A"), "4×5")
        XCTAssertEqual(P.fmt(b, upper: false, week: "A"), "4×8")
        XCTAssertEqual(P.fmt(b, upper: true, week: "B"), "4×8")
        XCTAssertEqual(P.fmt(b, upper: false, week: "B"), "4×5")
        let s = P.steps(b, fmt: "4×5")
        XCTAssertEqual(s.filter { $0.work }.count, 4)
        XCTAssertTrue(s.first!.label.contains("5 "))
    }

    func testSaturdayAlternatesRomanianDeadliftAndHipThrust() {
        let sam = P.day("sam")
        XCTAssertTrue(sam.blocks("A").contains { $0.ex == ["rdl", "shrugsBarre"] })
        XCTAssertTrue(sam.blocks("B").contains { $0.ex == ["hipThrust", "shrugsBarre"] })
    }

    func testEveryExerciseHasAName() {
        for d in P.days { for w in ["A", "B"] { for b in d.blocks(w) { for x in b.ex {
            XCTAssertNotNil(P.names[x], x)
        } } } }
    }

    func testTimerFormatting() {
        XCTAssertEqual(mmss(150), "2:30")
        XCTAssertEqual(mmss(9), "0:09")
        XCTAssertEqual(mmss(-3), "0:00")
    }
}

final class ImportSecurityTests: XCTestCase {
    private func freshStore() -> Store {
        let s = Store()
        s.data = DataFile()
        return s
    }

    func testValidBackupIsImported() {
        let s = freshStore()
        let json = #"{"v":1,"logs":[{"id":"x","date":"2026-12-07","day":"lun","week":"A","entries":[{"ex":"squat","fmt":"4×5","kg":80,"ok":true}]}],"weights":[{"id":"2026-12-07","date":"2026-12-07","kg":95.2}]}"#
        XCTAssertEqual(s.importJSON(json), 1)
        XCTAssertEqual(s.data.logs.first?.id, "2026-12-07-lun")   // identifiant recalculé, pas repris tel quel
        XCTAssertEqual(s.data.weights.count, 1)
    }

    func testMaliciousOrInvalidValuesAreRejected() {
        let s = freshStore()
        let json = #"""
        {"logs":[
        {"id":"a","date":"2026-13-45","day":"lun","week":"A","entries":[]},
        {"id":"b","date":"2026-12-07","day":"dimanche","week":"A","entries":[]},
        {"id":"c","date":"2026-12-07","day":"lun","week":"Z","entries":[]},
        {"id":"d","date":"2026-12-08","day":"mar","week":"B","entries":[
        {"ex":"squat","fmt":"4×5","kg":99999,"ok":true},
        {"ex":"<script>","fmt":"37","kg":10,"ok":true},
        {"ex":"squat","fmt":"drop table","kg":10,"ok":true},
        {"ex":"squat","fmt":"4×8","kg":-5,"ok":true},
        {"ex":"squat","fmt":"4×8","kg":70,"ok":false}]}],
        "weights":[{"id":"w","date":"2026-12-07","kg":5000},{"id":"w2","date":"nope","kg":90}]}
        """#
        XCTAssertEqual(s.importJSON(json), 1)
        XCTAssertEqual(s.data.logs.first?.entries.count, 1)
        XCTAssertEqual(s.data.logs.first?.entries.first?.kg, 70)
        XCTAssertTrue(s.data.weights.isEmpty)
    }

    func testOversizedOrMalformedInputIsRefused() {
        let s = freshStore()
        XCTAssertNil(s.importJSON(String(repeating: " ", count: Store.maxImportBytes + 1)))
        XCTAssertNil(s.importJSON("pas du json"))
        XCTAssertTrue(s.data.logs.isEmpty)
    }

    func testLoadClamping() {
        XCTAssertEqual(Store.clampKg(42.26), 42.3)
        XCTAssertNil(Store.clampKg(501))
        XCTAssertNil(Store.clampKg(-1))
        XCTAssertNil(Store.clampKg(.nan))
        XCTAssertNil(Store.clampKg(.infinity))
    }
}

final class RappelTests: XCTestCase {
    private let cal = RappelPlanner.calendar
    private func day(_ s: String) -> Date { D.f.date(from: s)! }   // minuit, heure locale

    func testWeeklyReminderOnChosenDaysAndTime() {
        // Lundi 14/12/2026 à 08:00 ; rappel lundi et jeudi à 18:30
        let now = cal.date(bySettingHour: 8, minute: 0, second: 0, of: day("2026-12-14"))!
        let r = Rappel(kind: .seance, days: [1, 4], hour: 18, minute: 30, start: day("2026-12-14"))
        let o = RappelPlanner.occurrences(r, after: now, limit: 4)
        XCTAssertEqual(o.count, 4)
        XCTAssertEqual(o.map { RappelPlanner.isoWeekday($0, cal) }, [1, 4, 1, 4])
        XCTAssertTrue(o.allSatisfy { cal.component(.hour, from: $0) == 18 && cal.component(.minute, from: $0) == 30 })
        XCTAssertEqual(D.string(o[0]), "2026-12-14")
    }

    func testEveryTwoWeeksSkipsOddWeeks() {
        let now = day("2026-12-14")
        let r = Rappel(kind: .pesee, days: [1], hour: 7, minute: 0, everyWeeks: 2, start: day("2026-12-14"))
        let o = RappelPlanner.occurrences(r, after: now, limit: 3).map(D.string)
        XCTAssertEqual(o, ["2026-12-14", "2026-12-28", "2027-01-11"])
    }

    func testEndDateStopsReminders() {
        let now = day("2026-12-14")
        let r = Rappel(kind: .pesee, days: [1, 2, 3, 4, 5, 6, 7], hour: 7, minute: 0,
                       start: day("2026-12-14"), end: day("2026-12-16"))
        XCTAssertEqual(RappelPlanner.occurrences(r, after: now, limit: 30).count, 3)
    }

    func testNoEndKeepsGoingAndPastTimesAreSkipped() {
        let now = cal.date(bySettingHour: 20, minute: 0, second: 0, of: day("2026-12-14"))!
        let r = Rappel(kind: .seance, days: [1], hour: 18, minute: 0, start: day("2026-12-01"))
        let o = RappelPlanner.occurrences(r, after: now, limit: 10)
        XCTAssertEqual(o.count, 10)
        XCTAssertEqual(D.string(o[0]), "2026-12-21")
    }

    func testDisabledOrEmptyReminderNeverFires() {
        var r = Rappel.preset(.seance); r.on = false
        XCTAssertTrue(RappelPlanner.occurrences(r, after: Date(), limit: 5).isEmpty)
        let e = Rappel(kind: .pesee, days: [], hour: 7, minute: 0)
        XCTAssertTrue(RappelPlanner.occurrences(e, after: Date(), limit: 5).isEmpty)
    }

    func testSanitizeBoundsValues() {
        let r = Rappel(kind: .pesee, days: [0, 3, 3, 9], hour: 30, minute: -4, everyWeeks: 12).sanitized
        XCTAssertEqual(r.days, [3])
        XCTAssertEqual(r.hour, 23)
        XCTAssertEqual(r.minute, 0)
        XCTAssertEqual(r.everyWeeks, 4)
    }
}

/// Fuzzing de l'import : des milliers d'entrées aléatoires ou malformées ne doivent ni planter l'app
/// ni laisser passer une valeur hors limites.
final class ImportFuzzTests: XCTestCase {
    private var rng = SystemRandomNumberGenerator()

    private func randomValue(_ depth: Int = 0) -> Any {
        switch Int.random(in: 0...7, using: &rng) {
        case 0: return Double.random(in: -1e9...1e9, using: &rng)
        case 1: return Int.random(in: Int.min / 2...Int.max / 2, using: &rng)
        case 2: return Bool.random(using: &rng)
        case 3: return ["squat", "lun", "4×5", "37", "A", "2026-12-07", "<script>", "", "'; DROP", String(repeating: "x", count: 300)].randomElement(using: &rng)!
        case 4: return NSNull()
        case 5 where depth < 3: return (0..<Int.random(in: 0...4, using: &rng)).map { _ in randomValue(depth + 1) }
        case 6 where depth < 3:
            let keys = ["id", "date", "day", "week", "entries", "ex", "fmt", "kg", "ok", "logs", "weights", "v"]
            var d: [String: Any] = [:]
            for _ in 0..<Int.random(in: 0...6, using: &rng) { d[keys.randomElement(using: &rng)!] = randomValue(depth + 1) }
            return d
        default: return "2026-12-0\(Int.random(in: 0...9, using: &rng))"
        }
    }

    func testRandomBackupsNeverBreakInvariants() throws {
        let s = Store()
        for _ in 0..<1500 {
            s.data = DataFile()
            let root: [String: Any] = ["logs": (0..<Int.random(in: 0...5, using: &rng)).map { _ in randomValue(1) },
                                       "weights": (0..<Int.random(in: 0...5, using: &rng)).map { _ in randomValue(1) }]
            guard JSONSerialization.isValidJSONObject(root),
                  let d = try? JSONSerialization.data(withJSONObject: root) else { continue }
            _ = s.importJSON(String(decoding: d, as: UTF8.self))
            for l in s.data.logs {
                XCTAssertTrue(Store.validDate(l.date))
                XCTAssertTrue(["A", "B"].contains(l.week))
                for e in l.entries { XCTAssertTrue((0.0...500.0).contains(e.kg)); XCTAssertNotNil(P.names[e.ex]) }
            }
            for w in s.data.weights { XCTAssertTrue(w.kg > 20 && w.kg < 300) }
        }
    }

    func testRandomBytesAreRejectedWithoutCrash() {
        let s = Store()
        for _ in 0..<500 {
            let bytes = (0..<Int.random(in: 0...400, using: &rng)).map { _ in UInt8.random(in: 0...255, using: &rng) }
            _ = s.importJSON(String(decoding: bytes, as: UTF8.self))
        }
    }
}

final class SanteMergeTests: XCTestCase {
    func testManualEntryWinsAndHealthFillsOtherDays() {
        let manual = [Weigh(id: "2026-12-10", date: "2026-12-10", kg: 95.0)]
        let sante = [Weigh(id: "2026-12-10", date: "2026-12-10", kg: 94.2, source: "sante"),
                     Weigh(id: "2026-12-11", date: "2026-12-11", kg: 94.6, source: "sante")]
        let m = Store.merge(manual, with: sante)
        XCTAssertEqual(m.count, 2)
        XCTAssertEqual(m.first { $0.date == "2026-12-10" }?.kg, 95.0)
        XCTAssertNil(m.first { $0.date == "2026-12-10" }?.source)
        XCTAssertEqual(m.first { $0.date == "2026-12-11" }?.source, "sante")
    }

    func testHealthUpdatesItsOwnPreviousImportAndRejectsAbsurdValues() {
        let old = [Weigh(id: "2026-12-11", date: "2026-12-11", kg: 94.6, source: "sante")]
        let sante = [Weigh(id: "2026-12-11", date: "2026-12-11", kg: 94.44, source: "sante"),
                     Weigh(id: "2026-12-12", date: "2026-12-12", kg: 4000, source: "sante"),
                     Weigh(id: "x", date: "pas une date", kg: 90, source: "sante")]
        let m = Store.merge(old, with: sante)
        XCTAssertEqual(m.count, 1)
        XCTAssertEqual(m.first?.kg, 94.4)
    }
}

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
        let day = Day(id: "lun", name: "Lundi", short: "Lun", title: "Haut A", upper: true, plan: [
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
        let force = Day(id: "lun", name: "Lundi", short: "Lun", title: "Haut A", upper: true, plan: [Block(kind: .heavy, ex: ["devInc"])])
        let velo = Day(id: "mar", name: "Mardi", short: "Mar", title: "Haut A", upper: true, plan: [Block(kind: .cardio, ex: ["velo"])])
        XCTAssertEqual(P.dayMinutes(velo, week: "A"), Int((P.minutes(velo.plan[0]) + 1).rounded()))
        XCTAssertEqual(P.dayMinutes(force, week: "A"), Int((P.minutes(force.plan[0]) + 1 + (Prefs.warmup ? 5 : 0)).rounded()))
    }

    /// Échauffement noté à partir de 3 min (morceaux additionnés, ex. coach fermé puis repris) ; avant, compté comme sauté
    func testEchauffementNoteSeulementApresTroisMinutes() {
        let s = Store()
        s.data = DataFile()
        let day = Day(id: "lun", name: "Lundi", short: "Lun", title: "Haut A", upper: true, plan: [Block(kind: .k37, ex: ["devMach"])])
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
        let m = Relances.message(tone: "coach", name: "", seance: "Haut A", seed: 12345)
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
}

final class CatchUpTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func testDeclaredStepGivesStepXPOnlyNoRecordNoPerfect() {
        let l1 = LogItem(id: "2027-01-01-lun", date: "2027-01-01", day: "lun", week: "A",
                         entries: [Entry(ex: "rowing", fmt: "37", kg: 25, ok: true, step: 0, res: "ok")])
        let l2 = LogItem(id: "2027-01-08-lun", date: "2027-01-08", day: "lun", week: "A",
                         entries: [Entry(ex: "rowing", fmt: "37", kg: 40, ok: true, step: 0, res: "ok", decl: true)])
        let p = Rewards.compute([l1, l2])
        XCTAssertEqual(p.xp, 40 + 20)
        XCTAssertEqual(p.records, 0)
        XCTAssertEqual(p.perfect, 1)
    }

    func testAtMostTwoRewardedSessionsPer24Hours() {
        func log(_ id: String, _ h: Double) -> LogItem {
            var l = LogItem(id: id, date: "2027-01-01", day: id, week: "A",
                            entries: [Entry(ex: "rowing", fmt: "37", kg: 25, ok: true, step: 0, res: "ok")])
            l.start = t0.addingTimeInterval(h * 3600)
            return l
        }
        // Deux séances la même nuit : les deux comptent ; une troisième dans les 24 h ne rapporte rien
        XCTAssertEqual(Rewards.compute([log("a", 0), log("b", 3)], prevues: { _ in 1 }).xp, 80)
        XCTAssertEqual(Rewards.compute([log("a", 0), log("b", 3), log("c", 20)], prevues: { _ in 1 }).xp, 80, "la 3e ne compte pas non plus pour le bonus")
        // Plus de 24 h après la première : de nouveau récompensée, et 3e séance de la semaine (+100 XP)
        XCTAssertEqual(Rewards.compute([log("a", 0), log("b", 3), log("c", 25)], prevues: { _ in 1 }).xp, 120 + Series.bonus3)
    }

    func testDeclaredStepsMustFitTimeAway() {
        XCTAssertTrue(Store.declarable(planned: [600, 600], away: 600))
        XCTAssertFalse(Store.declarable(planned: [600, 600, 600], away: 600))
        XCTAssertTrue(Store.declarable(planned: [], away: 0))
    }

    func testSessionClosesSixHoursAfterItStarted() {
        var d = Draft()
        d.started = t0
        XCTAssertTrue(d.isOpen(t0.addingTimeInterval(5 * 3600)), "Ouverte la même nuit, même après minuit")
        XCTAssertFalse(d.isOpen(t0.addingTimeInterval(6 * 3600 + 60)), "Jamais plus de 6 h")
        // Même avec une action récente : le délai part du début de la séance
        d.times = [TimeMark(b: 0, x: "rowing", l: "3", w: true, warm: false, s: t0.addingTimeInterval(5.5 * 3600), e: nil)]
        XCTAssertFalse(d.isOpen(t0.addingTimeInterval(6.5 * 3600)))
        XCTAssertFalse(Draft().isOpen(t0))
    }
}

final class RenouvellementTests: XCTestCase {
    func testReadsExpirationFromSignedProfile() {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict><key>ExpirationDate</key><date>2027-01-05T10:00:00Z</date></dict></plist>
        """
        // Le vrai profil entoure le XML de données binaires de signature
        let data = Data([0x30, 0x82, 0x01]) + Data(xml.utf8) + Data([0x00, 0xA0])
        XCTAssertEqual(Renouvellement.parse(data), ISO8601DateFormatter().date(from: "2027-01-05T10:00:00Z"))
        XCTAssertNil(Renouvellement.parse(Data("pas un profil".utf8)))
    }

    func testLevel100TakesAboutFourYearsAtMaxPace() {
        let total = Rewards.xpAt(level: 100)
        XCTAssertEqual(total, 202_856)
        // Au rythme maximal (1000 XP par semaine, bonus compris) : environ 4 ans
        let weeks = Double(total) / Double(Series.plafondSemaine)
        XCTAssertTrue((195.0...210.0).contains(weeks), "\(weeks) semaines")
    }
}

/// Animations d'exercices : mêmes contrôles que scripts/animations/engine.py, rejoués sur le code livré.
final class AnimTests: XCTestCase {
    private let segs: [(String, String, String)] = [("ankle", "knee", "shin"), ("knee", "hip", "thigh"), ("hip", "sh", "torso"), ("sh", "elbow", "up"),
                                                   ("elbow", "hand", "fore"), ("knee2", "hip", "thigh"), ("ankle2", "knee2", "shin"), ("toe", "ankle", "foot"), ("hand", "handEnd", "palm")]
    private let hiFor: [String: Set<String>] = ["dorsaux": ["torsoBack"], "pec_mil": ["torsoFront", "chest"], "pec_haut": ["torsoFront", "chest"], "traps": ["traps", "torsoBack"],
                                                "biceps": ["upper"], "triceps": ["upper"], "abdos": ["abs"], "quad": ["thigh"], "ischios": ["thigh"], "fess_max": ["glute"],
                                                "mollets": ["shin"], "lombaires": ["torsoBack"], "delt_ant": ["shoulder"], "delt_lat": ["shoulder"],
                                                "delt_post": ["shoulderBack", "shoulder"], "avantbras": ["fore"],
                                                "tibial": ["shin"], "adducteurs": ["thigh"], "obliques": ["abs"], "fess_moy": ["glute", "thigh"]]

    private func frames(_ s: AnimSpec) -> [[String: CGPoint]] {
        (0..<210).map { AnimEngine.joints(s, AnimEngine.k(s, Double($0) / 60)) }
    }

    func testEveryExerciseHasAnAnimation() {
        for ex in P.names.keys { XCTAssertTrue(ExerciseAnimation.available(ex), "\(ex) sans animation") }
    }

    func testHighlightMatchesMainMuscle() {
        for (ex, s) in AnimSpec.all {
            if Anatomy.cardio([ex]) { XCTAssertEqual(s.hi, ["heart"], "\(ex) : le cardio colore le cœur, pas les jambes"); continue }
            let want = (Anatomy.map[ex]?.0 ?? []).reduce(into: Set<String>()) { $0.formUnion(hiFor[$1] ?? []) }
            XCTAssertFalse(want.isDisjoint(with: s.hi), "\(ex) : la partie colorée ne correspond pas au muscle principal")
        }
    }

    func testMovementsAreCoherent() {
        let L = AnimEngine.len, g = AnimEngine.g
        for (ex, s) in AnimSpec.all {
            let F = frames(s)
            let front = s.view == .front
            // Longueurs constantes (pas de membre qui s'étire)
            for (a, b, n) in segs where F[0][a] != nil && F[0][b] != nil {
                if front && n == "fore" && s.foreScale != 1 { continue }
                // Buste qui tourne face à nous : la carrure se rétrécit, le segment du buste aussi
                if front && n == "torso" && s.a["rot"] != nil { continue }
                // Bras tendus vers l'avant, vus de face : raccourcis par la perspective
                if front && (n == "up" || n == "fore") && s.armIK != nil { continue }
                if n == "torso" && s.a["lift"] != nil { continue }
                let ls = F.map { AnimEngine.dist($0[a]!, $0[b]!) }
                XCTAssertLessThan(ls.max()! - ls.min()!, 0.5, "\(ex) : \(n) change de longueur")
                if !front { XCTAssertEqual(ls[0], L[n]!, accuracy: 0.5, "\(ex) : \(n) mal dimensionné") }
            }
            for f in F {
                for (j, p) in f {
                    let r: CGFloat = j == "head" ? 13 : 4
                    XCTAssertLessThanOrEqual(p.y + r, g + 2, "\(ex) : \(j) passe sous le sol")
                    XCTAssertGreaterThanOrEqual(p.y - r, -AnimEngine.top, "\(ex) : \(j) sort du cadre")
                }
                // Genou jamais en hyperextension ; coude jamais plié à l'envers (mouvements dans le plan du profil)
                if !front, let hip = f["hip"], let knee = f["knee"], let ank = f["ankle"] {
                    XCTAssertGreaterThanOrEqual(AnimEngine.cross(AnimEngine.sub(knee, hip), AnimEngine.sub(ank, knee)), -0.02 * L["thigh"]! * L["shin"]!, "\(ex) : genou à l'envers")
                }
                if !front && s.arm == "sagittal", let sh = f["sh"], let el = f["elbow"], let h = f["hand"] {
                    XCTAssertLessThanOrEqual(AnimEngine.cross(AnimEngine.sub(el, sh), AnimEngine.sub(h, el)), 0.05 * L["up"]! * L["fore"]!, "\(ex) : coude à l'envers")
                }
            }
            // Appuis fixes
            for j in s.fixed {
                let xs = F.map { $0[j]!.x }, ys = F.map { $0[j]!.y }
                XCTAssertLessThan(max(xs.max()! - xs.min()!, ys.max()! - ys.min()!), 0.6, "\(ex) : l'appui \(j) bouge")
            }
            // Fluidité : pas de saut, accélérations douces (départs et arrêts progressifs, pas un mouvement linéaire mécanique)
            for j in F[0].keys {
                let v = (1..<F.count).map { AnimEngine.dist(F[$0][j]!, F[$0 - 1][j]!) }
                XCTAssertLessThan(v.max()!, 3.5, "\(ex) : \(j) trop rapide")
                XCTAssertLessThan((1..<v.count).map { abs(v[$0] - v[$0 - 1]) }.max()!, 0.25, "\(ex) : à-coup sur \(j)")
            }
            // Machines : trajectoire droite imposée par le rail
            if let j = s.rail {
                let p0 = F[0][j]!, p1 = F.max { AnimEngine.dist($0[j]!, p0) < AnimEngine.dist($1[j]!, p0) }![j]!
                let d = max(AnimEngine.dist(p0, p1), 1)
                let dev = F.map { abs(AnimEngine.cross(AnimEngine.sub(p1, p0), AnimEngine.sub($0[j]!, p0))) / d }.max()!
                XCTAssertLessThan(dev, 1, "\(ex) : \(j) quitte son rail")
            }
            // Presse : rail dans l'axe de la hanche, pied à plat sur le plateau, plateau sur sa glissière
            if let j = s.rail, let through = s.railThrough {
                let p0 = F[0][j]!, p1 = F.max { AnimEngine.dist($0[j]!, p0) < AnimEngine.dist($1[j]!, p0) }![j]!
                let q = F[0][through]!
                XCTAssertLessThan(abs(AnimEngine.cross(AnimEngine.sub(p1, p0), AnimEngine.sub(q, p0))) / max(AnimEngine.dist(p0, p1), 1), 3, "\(ex) : rail décalé")
            }
            if let pa = s.plate {
                let u = AnimEngine.pol(.zero, 1, pa), v = CGPoint(x: -u.y, y: u.x)
                var track: (CGPoint, CGPoint)?
                for p in s.props { if case let .line(a, b, _, c) = p, c == 0xB5B5BC { track = (a, b) } }
                XCTAssertNotNil(track, "\(ex) : glissière absente")
                for f in F {
                    let c = f["plateC"]!, a = f["ankle"]!, t = f["toe"]!
                    let heel = CGPoint(x: c.x - u.x * 7, y: c.y - u.y * 7), mid = CGPoint(x: (a.x + t.x) / 2, y: (a.y + t.y) / 2)
                    XCTAssertLessThan(AnimEngine.dist(heel, mid), 0.5, "\(ex) : pied décollé du plateau")
                    if let (t0, t1) = track {
                        let low = CGPoint(x: c.x + v.x * 24, y: c.y + v.y * 24)
                        XCTAssertLessThan(abs(AnimEngine.cross(AnimEngine.sub(t1, t0), AnimEngine.sub(low, t0))) / AnimEngine.dist(t0, t1), 3, "\(ex) : plateau hors glissière")
                    }
                }
            }
            if let j = s.vertical {
                let xs = F.map { $0[j]!.x }
                XCTAssertLessThan(xs.max()! - xs.min()!, 14, "\(ex) : barre pas verticale")
            }
            let amp = F.flatMap { f in f.keys.map { AnimEngine.dist(F[0][$0]!, f[$0]!) } }.max()!
            XCTAssertGreaterThanOrEqual(amp, CGFloat(s.minAmp), "\(ex) : mouvement trop petit")
        }
    }
}

final class MissingKgTests: XCTestCase {
    func testCoachAsksForAMissingLoad() {
        let s = Store()
        s.data = DataFile()
        // Séance construite pour le test (indépendante du programme de départ)
        let day = Day(id: "lun", name: "Lundi", short: "Lun", title: "Haut A", upper: true, plan: [
            Block(kind: .classic, ex: ["shrugs", "machAbdos"], sets: 3, reps: "12", rest: 60, sw: 15),
            Block(kind: .classic, ex: ["releves"], sets: 3, reps: "12", rest: 60, sw: 15),
            P.cardio(fractionne: true), P.cardio(fractionne: false)])
        // Étape « shrugs + machine abdos » : pas de charge de départ pour les shrugs
        let i = day.blocks("A").firstIndex { $0.ex.contains("shrugs") }!
        XCTAssertEqual(s.missingKg(day: day, week: "A", block: i).map { $0.split(separator: "|").first.map(String.init) }, ["shrugs"])
        // Relevés de jambes : poids du corps, rien à demander
        let j = day.blocks("A").firstIndex { $0.ex.contains("releves") }!
        XCTAssertTrue(s.missingKg(day: day, week: "A", block: j).isEmpty)
        // Vélo (tranquille ou fractionné) : jamais de charge, même sans historique
        XCTAssertTrue(s.missingKg(day: day, week: "A", block: 2).isEmpty)
        XCTAssertTrue(s.missingKg(day: day, week: "A", block: 3).isEmpty)
        // Une fois la charge notée, plus rien ne manque
        let b = day.blocks("A")[i], f = P.fmt(b, upper: day.upper, week: "A")
        var d = s.draft(day.id, "A"); d.kg["shrugs|" + f] = 30; s.setDraft(d, day.id, "A")
        XCTAssertTrue(s.missingKg(day: day, week: "A", block: i).isEmpty)
    }
}

final class RangsImagesTests: XCTestCase {
    /// Rangs 4 à 10 : relâché → 2 intermédiaires → pose ; rangs 1 à 3 : image seule (effet au toucher)
    func testEachRankHasItsOwnArtAndPoseFrames() {
        XCTAssertEqual(Set(Ranks.list.map(\.image)).count, 10, "chaque rang a son propre personnage")
        for r in Ranks.list {
            let frames = RankArt.frames(r.image)
            XCTAssertEqual(frames.count, r.id >= 4 ? 4 : 1, "rang \(r.id)")
            for n in frames + [r.image + "_near", r.image + "_hint", r.image + "_shadow"] {
                XCTAssertNotNil(UIImage(named: n), n)
            }
            XCTAssertFalse(r.pose.isEmpty)
        }
    }
}

final class ResetTests: XCTestCase {
    /// Réinitialiser efface tout, sauf les pesées venues de Santé
    func testResetKeepsOnlyHealthWeights() {
        let s = Store()
        let saved = s.data
        defer { s.data = saved; s.save() }
        s.data.weights = [Weigh(id: "2026-12-01", date: "2026-12-01", kg: 80, source: "sante"),
                          Weigh(id: "2026-12-02", date: "2026-12-02", kg: 81)]
        s.data.logs = [LogItem(id: "x", date: "2026-12-01", day: "lun", week: "A", entries: [])]
        s.data.profile.name = "Yen"
        s.resetAll()
        XCTAssertEqual(s.data.weights.map(\.kg), [80])
        XCTAssertTrue(s.data.logs.isEmpty)
        XCTAssertEqual(s.data.profile.name, "")
        XCTAssertEqual(s.progression.xp, 0)
    }

    /// On n'efface que ce qui est coché
    func testResetOnlyPickedParts() {
        let s = Store()
        let saved = s.data
        defer { s.data = saved; s.save() }
        s.data.weights = [Weigh(id: "2026-12-02", date: "2026-12-02", kg: 81)]
        s.data.logs = [LogItem(id: "x", date: "2026-12-01", day: "lun", week: "A", entries: [])]
        s.reset([.pesees])
        XCTAssertTrue(s.data.weights.isEmpty)
        XCTAssertEqual(s.data.logs.count, 1, "Les séances ne sont pas cochées : elles restent")
        // Export partiel : seulement les pesées cochées
        let json = s.exportJSON([.seances])
        XCTAssertTrue(json.contains("\"logs\""))
        XCTAssertFalse(json.contains("\"weights\""))
    }
}

final class AbsenceTests: XCTestCase {
    /// Une absence couvre ses jours, bornes comprises
    func testAbsenceCoversItsDays() {
        let s = Store()
        let saved = s.data
        defer { s.data = saved; s.save() }
        s.data.absences = [Absence(start: "2026-12-20", end: "2026-12-27", kind: "vacances")]
        XCTAssertNotNil(s.absence(on: D.date("2026-12-20")))
        XCTAssertNotNil(s.absence(on: D.date("2026-12-27")))
        XCTAssertNil(s.absence(on: D.date("2026-12-28")))
        XCTAssertNil(s.absence(on: D.date("2026-12-19")))
    }

    /// L'ancienne « pause jusqu'au » devient une absence au chargement
    func testOldPauseBecomesAbsence() throws {
        let end = Date().addingTimeInterval(5 * 86_400)
        let json = "{\"pauseUntil\": \(end.timeIntervalSinceReferenceDate)}"
        let f = try JSONDecoder().decode(DataFile.self, from: Data(json.utf8))
        XCTAssertNil(f.pauseUntil)
        XCTAssertEqual(f.absences.count, 1)
        XCTAssertEqual(f.absences.first?.end, D.string(end))
    }
}

final class UncheckTests: XCTestCase {
    /// Décocher un exercice fait avec le coach : il disparaît de la séance enregistrée (et de l'XP)
    func testUncheckedExerciseLeavesTheLog() throws {
        let s = Store()
        let saved = s.data
        defer { s.data = saved; s.save() }
        s.data.drafts = [:]
        let day = P.days[0], wk = "A"
        let b = try XCTUnwrap(day.blocks(wk).first)
        let x = try XCTUnwrap(b.ex.first), f = P.fmt(b, upper: day.upper, week: wk)
        let now = Date()
        var d = Draft()
        d.started = now
        d.times = (0..<4).map { _ in TimeMark(b: 0, x: x, l: "7", w: true, warm: false, s: now, e: now) }
        d.res[x + "|" + f] = ExRes(state: "ok")
        s.setDraft(d, day.id, wk)
        XCTAssertTrue(s.buildLog(day: day, week: wk, s.draft(day.id, wk)).entries.contains { $0.ex == x && $0.step == 0 })
        s.clearResult(day: day.id, week: wk, block: 0, ex: x, key: x + "|" + f)
        XCTAssertFalse(s.buildLog(day: day, week: wk, s.draft(day.id, wk)).entries.contains { $0.ex == x && $0.step == 0 })
    }
}

final class LogEditTests: XCTestCase {
    /// Un exercice ajouté en plus ne rapporte ni XP d'étape, ni bonus parfait, ni record
    func testExtraExerciseGivesNoXP() {
        let base = [Entry(ex: "devCouche", fmt: "37", kg: 60, ok: true, step: 0, res: "ok")]
        var plus = base
        var e = Entry(ex: "curl", fmt: "37", kg: 20, ok: false, step: 0, res: "part")
        e.extra = true
        plus.append(e)
        let a = Rewards.compute([LogItem(id: "2026-12-01-lun", date: "2026-12-01", day: "lun", week: "A", entries: base)])
        let b = Rewards.compute([LogItem(id: "2026-12-01-lun", date: "2026-12-01", day: "lun", week: "A", entries: plus)])
        XCTAssertEqual(a.xp, b.xp)
        XCTAssertEqual(a.perfect, b.perfect)
    }

    /// Décocher tous les exercices d'une séance enregistrée la supprime
    func testEmptiedLogIsDeleted() {
        let s = Store()
        let saved = s.data
        defer { s.data = saved; s.save() }
        var l = LogItem(id: "2026-12-01-lun", date: "2026-12-01", day: "lun", week: "A",
                        entries: [Entry(ex: "devCouche", fmt: "37", kg: 60, ok: true, step: 0, res: "ok")])
        s.data.logs = [l]
        l.entries = []
        s.updateLog(l)
        XCTAssertTrue(s.data.logs.isEmpty)
    }
}

final class XPCapTests: XCTestCase {
    private func entry(_ step: Int, _ res: String = "ok", kg: Double = 50) -> Entry {
        Entry(ex: "devCouche", fmt: "37", kg: kg, ok: res == "ok", step: step, res: res)
    }

    /// Au plus 8 étapes rapportent de l'XP dans une séance
    func testOnlyEightStepsPay() {
        let l = LogItem(id: "2026-12-01-lun", date: "2026-12-01", day: "lun", week: "A", entries: (0..<12).map { entry($0) })
        XCTAssertEqual(Rewards.compute([l]).perLog[l.id], Rewards.maxPaidSteps * (Rewards.stepXP + Rewards.perfectStepXP))
    }

    /// Une séance enregistrée garde au plus son XP : cocher après coup n'en ajoute pas, décocher en retire
    func testEditedLogXPOnlyGoesDown() {
        let s = Store()
        let saved = s.data
        defer { s.data = saved; s.save() }
        s.data.logs = [LogItem(id: "2026-12-01-lun", date: "2026-12-01", day: "lun", week: "A", entries: [entry(0, "skip")])]
        s.save()
        let before = s.progression.xp
        var l = s.data.logs[0]
        l.entries = [entry(0), entry(1)]
        s.updateLog(l)
        XCTAssertEqual(s.progression.xp, before)
        XCTAssertEqual(s.data.logs[0].entries.filter { $0.late == true }.count, 1)
    }

    /// Corriger une charge vers le haut ne crée pas de record
    func testRaisedWeightMakesNoRecord() {
        var a = LogItem(id: "2026-12-01-lun", date: "2026-12-01", day: "lun", week: "A", entries: [entry(0, kg: 50)])
        var b = LogItem(id: "2026-12-03-lun", date: "2026-12-03", day: "lun", week: "A", entries: [entry(0, kg: 50)])
        a.xpCap = nil
        b.entries[0].kg = 80
        b.entries[0].kg0 = 50
        XCTAssertEqual(Rewards.compute([a, b]).records, 0)
    }

    /// Étape pour une seule séance : présente ce jour-là, absente les autres
    func testSessionOnlyStep() {
        var d = P.days[0]
        d.plan.append(Block(kind: .k37, ex: ["biceps"], only: "2026-12-16"))
        XCTAssertEqual(d.blocks("A", on: "2026-12-16").count, P.days[0].blocks("A", on: "2026-12-16").count + 1)
        XCTAssertEqual(d.blocks("A", on: "2026-12-17").count, P.days[0].blocks("A", on: "2026-12-17").count)
    }
}

final class ConsistencyTests: XCTestCase {
    /// Une deuxième séance du même jour est gardée à côté de la première
    func testSecondSessionSameDayIsKept() {
        let s = Store()
        let saved = s.data
        defer { s.data = saved; s.save() }
        s.data.logs = [LogItem(id: "2026-12-16-lun", date: "2026-12-16", day: "lun", week: "A", entries: [])]
        XCTAssertEqual(s.uniqueLogId("2026-12-16-lun"), "2026-12-16-lun-2")
        XCTAssertEqual(s.uniqueLogId("2026-12-16-mar"), "2026-12-16-mar")
    }

    /// Les séances prévues suivent l'ordre du programme sur les jours d'entraînement, et sautent les absences
    func testPlannedDaysFollowProgramOrder() throws {
        let s = Store()
        let saved = s.data
        defer { s.data = saved; s.save() }
        s.data.logs = []
        s.data.absences = []
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        let days = (0..<14).compactMap { cal.date(byAdding: .day, value: $0, to: Date()) }.map(D.string)
        let planned = days.compactMap { s.plannedDay(on: $0)?.id }
        XCTAssertEqual(Array(planned.prefix(4)), P.days.prefix(4).map(\.id))
        let first = try XCTUnwrap(days.first { s.plannedDay(on: $0) != nil })
        s.data.absences = [Absence(start: first, end: first, kind: "vacances")]
        XCTAssertNil(s.plannedDay(on: first))
        XCTAssertEqual(days.compactMap { s.plannedDay(on: $0)?.id }.first, P.days.first?.id)
    }

    /// Les absences partent dans l'export et reviennent à l'import
    func testAbsencesExportAndImport() {
        let s = Store()
        let saved = s.data
        defer { s.data = saved; s.save() }
        s.data.absences = [Absence(start: "2027-01-02", end: "2027-01-09", kind: "blessure")]
        let json = s.exportJSON([.absences])
        s.data.absences = []
        _ = s.importJSON(json)
        XCTAssertEqual(s.data.absences.map(\.kind), ["blessure"])
    }
}

final class BannerTests: XCTestCase {
    /// Étape qui rapporte : bandeau vert avec l'XP ; sinon, la raison
    func testStepBannerSaysXPOrWhy() {
        let ok = Banner.step(0, xp: Rewards.stepXP + Rewards.perfectStepXP, reason: nil)
        XCTAssertTrue(ok.earned)
        XCTAssertTrue(ok.detail.contains("XP"))
        let none = Banner.step(1, xp: 0, reason: "étape faite trop vite")
        XCTAssertFalse(none.earned)
        XCTAssertTrue(ok.party && none.party, "une étape terminée a toujours la grande fête")
        XCTAssertFalse(Banner.exercise("Développé", state: "ok").party, "un exercice : petite fête")
        XCTAssertTrue(none.detail.contains("trop vite"))
    }
}

/// Volume par muscle (méthode fractionnelle) et couverture du programme de départ
final class VolumeTests: XCTestCase {
    func testFractionalSets() {
        let d = Day(id: "lun", name: "Lundi", short: "Lun", title: "Haut A", upper: false,
                    plan: [Block(kind: .classic, ex: ["legCurl"], sets: 3), Block(kind: .k37, ex: ["legExt"])])
        let v = Dictionary(uniqueKeysWithValues: Volume.weekly([d], week: "A").map { ($0.muscle, $0) })
        XCTAssertEqual(v["ischios"]?.sets, 3, "3 séries, ischios principal")
        XCTAssertEqual(v["mollets"]?.sets, 1.5, "en soutien : une demi-série par série")
        XCTAssertEqual(v["quad"]?.sets, 4, "un cycle 3/7 vaut 2 séries, 2 cycles")
        XCTAssertEqual(v["mollets"]?.primaryDays, 0)
        XCTAssertEqual(v["mollets"]?.anyDays, 1)
    }

    func testDefaultProgramTrainsEveryPortion() {
        for w in ["A", "B"] {
            for l in Volume.weekly(P.defaultDays, week: w) {
                XCTAssertGreaterThan(l.sets, 0, "\(l.muscle) jamais travaillé en semaine \(w)")
                // Péroniers (soutien des mollets), lombaires (soutien du soulevé de terre roumain, des haussements d'épaules et des
                // flexions latérales) et grand droit de l'abdomen (soutien des rotations et flexions latérales) : choix du programme
                if !["peroniers", "lombaires", "abdos"].contains(l.muscle) { XCTAssertGreaterThanOrEqual(l.primaryDays, 1, "\(l.muscle) jamais en principal en semaine \(w)") }
            }
        }
    }

    func testNewExercisesAndTwiceAWeek() {
        for x in ["relevesPointes", "adduct", "rotPoulie"] {
            XCTAssertNotNil(P.names[x], x)
            XCTAssertNotNil(Anatomy.map[x], x)
        }
        XCTAssertTrue(Store.bodyweight.contains("relevesPointes"))
    }

    /// Programme Haut / Bas (2.7.0) : chaque exercice a sa fiche complète et chaque muscle est dans la zone utile
    func testProgrammeHautBas() {
        let nouveaux = ["tirageHoriz", "tirageVertSerre", "curlBarre", "curlMarteau", "tricepsPronation", "tricepsSupination",
                        "elevLatHalt", "rotPoulieBasse", "shrugsBarre", "superSquat", "fentesHack", "molletsSuperSquat", "abduct", "vLateral"]
        let groupes = Set(P.groups.flatMap(\.ex))
        for x in nouveaux {
            XCTAssertNotNil(P.names[x], x); XCTAssertNotNil(Anatomy.map[x], x); XCTAssertNotNil(P.defaults[x], x)
            XCTAssertTrue(groupes.contains(x), "\(x) absent de la bibliothèque")
            XCTAssertNotEqual(P.icon(x), "dumbbell", "\(x) sans icône propre")
            XCTAssertTrue(ExerciseAnimation.available(x), "\(x) sans animation")
        }
        // Tous les exercices du programme de départ sont dans la bibliothèque
        for d in P.defaultDays { for b in d.plan { for x in b.ex { XCTAssertTrue(groupes.contains(x), x) } } }
        // Haut et bas 2 fois par semaine, une seule étape Force par séance
        XCTAssertEqual(P.defaultDays.filter(\.upper).count, 2)
        for d in P.defaultDays { for w in ["A", "B"] {
            XCTAssertEqual(d.blocks(w, on: "2026-01-01").filter { $0.kind == .heavy }.count, 1, "\(d.title) semaine \(w)")
        } }
        // Semaine A : soulevé de terre roumain ; semaine B : hip thrust
        let bas = P.defaultDays[1]
        XCTAssertTrue(bas.blocks("A", on: "2026-01-01").contains { $0.ex.contains("rdl") })
        XCTAssertTrue(bas.blocks("B", on: "2026-01-01").contains { $0.ex.contains("hipThrust") })
        XCTAssertFalse(bas.blocks("A", on: "2026-01-01").contains { $0.ex.contains("hipThrust") })
        // Lundi et jeudi : mêmes exercices, étapes distinctes
        XCTAssertEqual(P.defaultDays[0].plan.map(\.ex), P.defaultDays[2].plan.map(\.ex))
        XCTAssertTrue(Set(P.defaultDays[0].plan.map(\.id)).isDisjoint(with: P.defaultDays[2].plan.map(\.id)))
        // Volume : 10 à 24 séries par semaine pour les muscles principaux du programme
        for w in ["A", "B"] {
            let v = Dictionary(uniqueKeysWithValues: Volume.weekly(P.defaultDays, week: w).map { ($0.muscle, $0.sets) })
            for m in ["pec_haut", "dorsaux", "delt_lat", "biceps", "triceps", "quad", "ischios", "fess_max", "mollets", "adducteurs"] {
                XCTAssertGreaterThanOrEqual(v[m] ?? 0, 10, "\(m) semaine \(w) : \(v[m] ?? 0) séries")
                XCTAssertLessThanOrEqual(v[m] ?? 99, 24, "\(m) semaine \(w) : \(v[m] ?? 0) séries")
            }
        }
    }

    func testNewMuscleImagesExist() {
        for sx in ["h", "f"] { for g in ["tibial", "peroniers", "adducteurs"] {
            XCTAssertNotNil(UIImage(named: "mg_\(sx)_\(g)"), "mg_\(sx)_\(g)")
        } }
    }
}

/// Fuzzing : tout ce qu'un utilisateur peut coller ou taper, volontairement ou non.
/// Graine fixe (reproductible), 400 essais : quelques secondes seulement.
final class SaisiesHostilesTests: XCTestCase {
    struct Graine: RandomNumberGenerator {
        var s: UInt64
        mutating func next() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
    }
    static let pieges = ["", " ", "\u{0}", "\n\t\r", "%@ %lld %n %s %%", "\\", "\"", "'", "<script>alert(1)</script>", "<img src=x onerror=alert(1)>",
                         "${7*7}", "'; DROP TABLE logs;--", "\u{202E}gnp.exe", "\u{2066}a\u{2069}", "\u{200B}\u{200D}\u{FEFF}", "👨‍👩‍👧‍👦", "🏋🏽‍♀️", "🇧🇪",
                         "e\u{301}\u{301}\u{301}", "ﷺ", "مرحبا", "日本語", "Z̴̡̛͓a̷l̸g̵o", "\u{FFFD}", "\u{10FFFF}", String(repeating: "A", count: 5000),
                         String(repeating: "💪", count: 41), "NaN", "-0", "1e309", "null", "{}", "[]"]
    private func fresh() -> Store { let s = Store(); s.data = DataFile(); return s }
    private func hostile(_ g: inout Graine) -> String {
        (0..<Int.random(in: 1...4, using: &g)).map { _ in
            Bool.random(using: &g) ? Self.pieges.randomElement(using: &g)!
                : String((0..<Int.random(in: 0...12, using: &g)).map { _ in Character(Unicode.Scalar(UInt32.random(in: 1...0x2FFF, using: &g)) ?? Unicode.Scalar(UInt8(63))) })
        }.joined()
    }
    private func sain(_ t: String, _ max: Int) -> Bool {
        t.count <= max && t == t.trimmingCharacters(in: .whitespacesAndNewlines)
            && !t.unicodeScalars.contains { $0.value < 0x20 || (0x202A...0x202E).contains($0.value) || (0x2066...0x2069).contains($0.value) }
    }

    func testNomsSaisisToujoursPropres() {
        var g = Graine(s: 37)
        let s = fresh()
        for _ in 0..<400 {
            let n = hostile(&g)
            let clean = Store.cleanText(n, max: 30)
            XCTAssertTrue(sain(clean, 30), "prénom mal nettoyé : \(n.debugDescription)")
            if let id = s.addCustom(n) { XCTAssertTrue(sain(s.data.customEx[id] ?? "", 40) && !(s.data.customEx[id] ?? "").isEmpty) }
            if s.data.customEx.count >= 190 { s.data.customEx = [:] }
        }
        XCTAssertEqual(Store.cleanText(String(repeating: "💪", count: 41), max: 40).count, 40)
        XCTAssertEqual(Store.cleanText("\u{202E}abc\u{0}"), "abc")
    }

    func testImportNePlanteJamais() {
        var g = Graine(s: 7)
        let base = #"{"v":2,"logs":[{"id":"x","date":"2026-12-07","day":"lun","week":"A","entries":[{"ex":"squat","fmt":"4×5","kg":80,"ok":true,"why":"W"}]}],"weights":[{"id":"2026-12-07","date":"2026-12-07","kg":95.2}],"customEx":{"c_1":"N"},"absences":[{"id":"a","start":"2026-12-01","end":"2026-12-03","kind":"vacances"}]}"#
        for i in 0..<400 {
            let s = fresh()
            let txt: String
            switch i % 3 {
            case 0: txt = hostile(&g)                                    // n'importe quoi
            case 1:                                                      // fichier valide abîmé au hasard
                var c = Array(base)
                for _ in 0..<Int.random(in: 1...6, using: &g) {
                    let k = Int.random(in: 0..<c.count, using: &g)
                    if Bool.random(using: &g) { c.remove(at: k) } else { c.insert(Self.pieges.randomElement(using: &g)!.first ?? Character("x"), at: k) }
                }
                txt = String(c)
            default:                                                     // fichier valide, champs texte piégés
                let p = { (x: String) in String(data: try! JSONEncoder().encode(x), encoding: .utf8)! }
                txt = base.replacingOccurrences(of: #""W""#, with: p(hostile(&g))).replacingOccurrences(of: #""N""#, with: p(hostile(&g)))
                    .replacingOccurrences(of: "80", with: ["1e309", "-5", "500.04", "0", "\"80\"", "null"].randomElement(using: &g)!)
            }
            _ = s.importJSON(txt)
            for (k, v) in s.data.customEx { XCTAssertTrue(k.hasPrefix("c_") && sain(v, 40) && !v.isEmpty) }
            for l in s.data.logs { for e in l.entries { XCTAssertTrue((0.0...500.0).contains(e.kg)); if let w = e.why { XCTAssertTrue(sain(w, 40)) } } }
            XCTAssertTrue(s.data.weights.allSatisfy { $0.kg > 20 && $0.kg < 300 })
        }
    }

    func testAllerRetourAvecEmojisEtAccents() {
        let s = fresh()
        let noms = ["Développé 🏋🏽‍♀️", "مرحبا", "日本語の練習", "Tirage \"serré\" <prise>", String(repeating: "💪", count: 40)]
        for n in noms { XCTAssertNotNil(s.addCustom(n), n) }
        let t = fresh()
        XCTAssertNotNil(t.importJSON(s.exportJSON()))
        XCTAssertEqual(Set(t.data.customEx.values), Set(noms))
    }
}

final class RangsDeTestTests: XCTestCase {
    /// Les données du test de fluidité « tous débloqués » atteignent bien le dernier rang
    func testSeancesDeTestAtteignentLeRang10() {
        XCTAssertEqual(Rewards.compute(Store.seancesDeTest(jours: 1150)).rank, 10)
    }

    /// Suppression d'une séance : l'entraînement de Santé est retrouvé même s'il commence ou finit
    /// quelques secondes à côté de la séance (entraînement en direct), jamais une autre séance du jour
    func testEntrainementSanteRetrouvePourLaSeance() {
        let d = Date(timeIntervalSince1970: 1_800_000_000)
        let s = d, e = d.addingTimeInterval(3600)
        XCTAssertTrue(Sante.chevauche(s.addingTimeInterval(-40), e.addingTimeInterval(25), s, e), "entraînement en direct décalé de quelques secondes")
        XCTAssertTrue(Sante.chevauche(s.addingTimeInterval(90), e.addingTimeInterval(-60), s, e))
        XCTAssertFalse(Sante.chevauche(e.addingTimeInterval(3 * 3600), e.addingTimeInterval(4 * 3600), s, e), "séance du soir : intacte")
        XCTAssertFalse(Sante.chevauche(s.addingTimeInterval(-2 * 3600), s.addingTimeInterval(-3 * 60), s, e), "séance du matin : intacte")
    }


    /// Santé : la musculation ne compte pas le temps du vélo (vélo au début ou à la fin retranché, au milieu en pause)
    func testMusculationSansLeVelo() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000), m = 60.0
        let fin = Sante.strengthSpan(start: t0, end: t0 + 112 * m, bikes: [DateInterval(start: t0 + 92 * m, end: t0 + 112 * m)])
        XCTAssertEqual(fin.end.timeIntervalSince(fin.start), 92 * m)
        XCTAssertTrue(fin.pauses.isEmpty)
        let debut = Sante.strengthSpan(start: t0, end: t0 + 100 * m, bikes: [DateInterval(start: t0 + 1 * m, end: t0 + 21 * m)])
        XCTAssertEqual(debut.start, t0 + 21 * m)
        let milieu = Sante.strengthSpan(start: t0, end: t0 + 100 * m, bikes: [DateInterval(start: t0 + 40 * m, end: t0 + 60 * m)])
        XCTAssertEqual(milieu.start, t0); XCTAssertEqual(milieu.end, t0 + 100 * m)
        XCTAssertEqual(milieu.pauses, [DateInterval(start: t0 + 40 * m, end: t0 + 60 * m)])
        XCTAssertEqual(Sante.pauseEvents(milieu.pauses).count, 2)
        let rien = Sante.strengthSpan(start: t0, end: t0 + 60 * m, bikes: [])
        XCTAssertEqual(rien.end, t0 + 60 * m)
    }

    /// Séries automatiques : tempo de l'exercice, sinon de tous, sinon 4 s ; +5 % par série ; échantillons bornés et limités à 30
    func testTempoAppris() {
        var e: [String: [Double]] = [:]
        XCTAssertEqual(Tempo.secondes("curlBarre", e, ajuste: 0), 4)
        Tempo.noter("curlBarre", secondes: 9, reps: 3, dans: &e)                     // 3 s/rép.
        XCTAssertEqual(Tempo.secondes("curlBarre", e, ajuste: 0), 3, accuracy: 0.001)
        XCTAssertEqual(Tempo.secondes("poulPecs", e, ajuste: 0), 3, accuracy: 0.001, "exercice nouveau : tempo du haut du corps")
        Tempo.noter("squat", secondes: 15, reps: 3, dans: &e)                        // 5 s/rép. au bas du corps
        XCTAssertEqual(Tempo.secondes("legExt", e, ajuste: 0), 5, accuracy: 0.001, "exercice nouveau du bas : tempo du bas")
        XCTAssertEqual(Tempo.secondes("poulPecs", e, ajuste: 0), 3, accuracy: 0.001, "le bas ne compte pas pour le haut")
        XCTAssertEqual(Tempo.secondes("releves", e, ajuste: 0), 4, accuracy: 0.001, "abdos sans série : tempo de tous")
        e["squat"] = nil
        XCTAssertEqual(Tempo.secondes("curlBarre", e, ajuste: 0.5), 3.5, accuracy: 0.001)
        XCTAssertEqual(Tempo.duree("curlBarre", reps: 5, e, ajuste: 0), 5 * 3 * 1.05 * 1.05, accuracy: 0.001)
        Tempo.noter("curlBarre", secondes: 2, reps: 7, dans: &e)                     // trop rapide : écarté
        Tempo.noter("curlBarre", secondes: 300, reps: 3, dans: &e)                   // téléphone oublié : écarté
        XCTAssertEqual(e["curlBarre"]?.count, 1)
        for _ in 0..<40 { Tempo.noter("curlBarre", secondes: 12, reps: 3, dans: &e) }
        XCTAssertEqual(e["curlBarre"]?.count, 30)
        XCTAssertEqual(Tempo.secondes("curlBarre", e, ajuste: 0), 4, accuracy: 0.001)
        XCTAssertEqual(Tempo.secondes("curlBarre", e, ajuste: 9), 8, "borné à 8 s")
    }

    /// Tempo appris : copié dans l'export et les copies, nettoyé à la lecture, repris à l'import sans écraser ce qui est appris
    func testTempoSauvegarde() {
        let avant = Tempo.echantillons()
        defer { Tempo.remplacer(avant) }
        XCTAssertEqual(Tempo.nettoyer(["squat": [3, 50, 0.1], "x y": [3], "legExt": [99]]), ["squat": [3]])
        Tempo.remplacer(["squat": [3]])
        let s = Store(); s.data = DataFile()
        XCTAssertTrue(s.exportJSON().contains("\"tempo\""))
        Tempo.remplacer(["squat": [5]])
        _ = s.importJSON(#"{"v":2,"tempo":{"squat":[3],"legExt":[4]}}"#)
        XCTAssertEqual(Tempo.echantillons(), ["squat": [5], "legExt": [4]], "l'exercice déjà appris garde son tempo")
        var f = DataFile(); f.tempo = ["legCurl": [6]]
        let copie = try! JSONDecoder().decode(DataFile.self, from: JSONEncoder().encode(f))
        s.restore(copie)
        XCTAssertEqual(Tempo.echantillons(), ["legCurl": [6]], "restauration : le tempo de la copie")
        XCTAssertNil(s.data.tempo, "le fichier de l'app ne le garde pas")
        Tempo.reinitialiser()
        XCTAssertEqual(Tempo.echantillons(), [:])
    }

    /// Retirer / ajouter un exercice pour aujourd'hui seulement ou dans le programme
    func testEditionAujourdhuiOuProgramme() {
        let d = "2026-12-21", demain = "2026-12-22"
        let b = Block(kind: .k37, ex: ["poulPecs", "curlBarre"]), c = Block(kind: .k37, ex: ["legExt"])
        var plan = [b, c]
        let jour = { (date: String) in Day(id: "x", name: "", short: "", title: "", upper: true, plan: plan).blocks("A", on: date).map(\.ex) }
        Edition.retirer("poulPecs", de: b.id, &plan, jour: d)
        XCTAssertEqual(jour(d), [["curlBarre"], ["legExt"]], "aujourd'hui : l'écarté n'y est plus, à la même place")
        XCTAssertEqual(jour(demain), [["poulPecs", "curlBarre"], ["legExt"]], "demain : le programme est intact")
        let v = plan.first { $0.base == b.id }!
        XCTAssertEqual(Edition.retires(v, plan), ["poulPecs"])
        Edition.ajouter("shrugs", a: v.id, &plan, jour: d)
        XCTAssertEqual(jour(d).first, ["curlBarre", "shrugs"], "une 2e modification du jour touche la même version")
        let v2 = plan.first { $0.id == v.id }!
        XCTAssertTrue(Edition.duJourSeulement("shrugs", v2, plan), "ajouté aujourd'hui : seulement « aujourd'hui » pour le retirer")
        XCTAssertFalse(Edition.duJourSeulement("curlBarre", v2, plan), "exercice du programme : les deux propositions")
        XCTAssertFalse(Edition.duJourSeulement("curlBarre", b, plan))
        Edition.remettre(v.id, &plan)
        XCTAssertEqual(jour(d), jour(demain), "remettre : l'étape redevient celle du programme")
        XCTAssertEqual(plan.count, 2)
        Edition.retirer("legExt", de: c.id, &plan, jour: d)
        plan = Edition.nettoyer(plan, avant: d)
        XCTAssertEqual(jour(d), [["poulPecs", "curlBarre"]], "dernier exercice retiré aujourd'hui : l'étape disparaît ce jour-là")
        XCTAssertEqual(jour(demain).count, 2)
        plan = Edition.nettoyer(plan, avant: demain)
        XCTAssertEqual(plan.count, 2, "le lendemain, la version du jour passée est retirée")
        XCTAssertNil(plan[1].sauf)
        Edition.retirer("poulPecs", de: b.id, &plan, jour: nil)
        Edition.ajouter("shrugs", a: b.id, &plan, jour: nil)
        XCTAssertEqual(jour(demain).first, ["curlBarre", "shrugs"], "dans le programme")
        Edition.retirer("curlBarre", de: b.id, &plan, jour: nil); Edition.retirer("shrugs", de: b.id, &plan, jour: nil)
        XCTAssertEqual(Edition.nettoyer(plan, avant: d).count, 1, "étape vidée dans le programme : supprimée")
    }

    /// Réglages : lus, nettoyés (clés connues, valeurs plausibles), réappliqués ; JSON aller-retour
    func testReglagesCopie() {
        let u = UserDefaults(suiteName: "test-reglages")!
        u.removePersistentDomain(forName: "test-reglages")
        u.set(false, forKey: "sound"); u.set(3, forKey: "relDays"); u.set("doux", forKey: "relTone"); u.set(true, forKey: "sante")
        let r = Reglages.lire(u)
        XCTAssertEqual(r["sound"], .b(false)); XCTAssertEqual(r["relDays"], .n(3)); XCTAssertEqual(r["relTone"], .s("doux"))
        XCTAssertNil(r["sante"], "Santé se reconnecte sur chaque téléphone")
        let json = try! JSONEncoder().encode(r)
        XCTAssertEqual(try! JSONDecoder().decode([String: Reglages.Valeur].self, from: json), r)
        XCTAssertEqual(Reglages.nettoyer(["x": .b(true), "idleMin": .n(.infinity), "relTone": .s(String(repeating: "a", count: 80))]), [:])
        let v = UserDefaults(suiteName: "test-reglages-2")!
        v.removePersistentDomain(forName: "test-reglages-2")
        Reglages.appliquer(r, v)
        XCTAssertEqual(v.object(forKey: "sound") as? Bool, false); XCTAssertEqual(v.object(forKey: "relDays") as? Double, 3)
        Reglages.effacer(v)
        XCTAssertNil(v.object(forKey: "sound"))
    }

    /// Tempo d'un seul exercice : les autres gardent le leur ; il repart du tempo de sa partie du corps
    func testTempoUnExercice() {
        let avant = Tempo.echantillons()
        defer { Tempo.remplacer(avant) }
        Tempo.remplacer(["poulPecs": [3], "curlBarre": [5], "legExt": [4]])
        XCTAssertEqual(Tempo.depart("poulPecs"), 5, accuracy: 0.001, "sans ses séries : le tempo du haut (curl)")
        Tempo.reinitialiser("poulPecs")
        XCTAssertEqual(Tempo.echantillons(), ["curlBarre": [5], "legExt": [4]])
    }

    /// Les séries 3/7 portent leur nombre de répétitions ; les autres formats non
    func testSeriesAvecRepetitions() {
        let b = Block(kind: .k37, ex: ["poulPecs", "curlBarre"])
        let w = P.steps(b, fmt: "37").filter(\.work)
        XCTAssertEqual(w.prefix(5).compactMap(\.reps), [3, 4, 5, 6, 7])
        XCTAssertTrue(P.steps(Block(kind: .classic, ex: ["poulPecs"]), fmt: "cl").allSatisfy { $0.reps == nil })
    }

    /// Calories estimées pour Santé (sans montre) : MET selon le format, sans le vélo
    func testCaloriesEstimees() {
        XCTAssertEqual(Sante.kcalEstimees(fmts: ["37"], kg: 80, secondes: 3600), (5.8 - 1) * 80)
        XCTAssertEqual(Sante.kcalEstimees(fmts: ["cl", "cardio"], kg: 80, secondes: 1800), ((3.5 - 1) * 80 / 2).rounded())
        XCTAssertNil(Sante.kcalEstimees(fmts: ["37"], kg: nil, secondes: 3600), "sans pesée, pas d'estimation")
        XCTAssertNil(Sante.kcalEstimees(fmts: ["cardio"], kg: 80, secondes: 3600))
    }
}
