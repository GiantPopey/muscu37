import XCTest
@testable import Muscu37

final class ProgramTests: XCTestCase {
    func testSuperset37HasFourCyclesAndThreeStationChanges() {
        let b = Block(kind: .k37, ex: ["devMach", "rowing"])
        let s = P.steps(b, fmt: "37")
        XCTAssertEqual(s.filter { $0.work }.count, 20)            // 4 cycles × 5 séries
        XCTAssertEqual(s.filter { !$0.work && $0.secs == 15 }.count, 16)
        XCTAssertEqual(s.filter { $0.label == "Change de poste" }.count, 3)
        XCTAssertEqual(s.first?.label, "3 répétitions")
        XCTAssertEqual(s.last?.label, "7 répétitions")
    }

    func testUnilateralCycleHasNoFifteenSecondRest() {
        let b = Block(kind: .k37, ex: ["poulFess"])
        let s = P.steps(b, fmt: "37")
        XCTAssertEqual(s.filter { $0.work }.count, 20)            // 2 cycles × 5 × 2 côtés
        XCTAssertEqual(s.filter { !$0.work }.map(\.secs), [150])
    }

    func testHeavyFormatAlternatesBetweenWeeks() {
        let b = Block(kind: .heavy, ex: ["squat"])
        XCTAssertEqual(P.fmt(b, upper: true, week: "A"), "4×5")
        XCTAssertEqual(P.fmt(b, upper: false, week: "A"), "4×8")
        XCTAssertEqual(P.fmt(b, upper: true, week: "B"), "4×8")
        XCTAssertEqual(P.fmt(b, upper: false, week: "B"), "4×5")
        let s = P.steps(b, fmt: "4×5")
        XCTAssertEqual(s.filter { $0.work }.count, 4)
        XCTAssertTrue(s.first!.label.contains("5 rép."))
    }

    func testSaturdayAlternatesHipThrustAndCableGlutes() {
        let sam = P.day("sam")
        XCTAssertTrue(sam.blocks("A").contains { $0.ex == ["hipThrust"] })
        XCTAssertTrue(sam.blocks("B").contains { $0.ex == ["poulFess"] })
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
