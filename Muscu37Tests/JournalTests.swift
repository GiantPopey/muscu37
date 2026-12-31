import XCTest
@testable import Muscu37
import HealthKit
import UIKit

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
        // Supprimée il y a peu : Santé efface encore cet identifiant
        let avant = UserDefaults.standard.object(forKey: Sante.cleRetraits)
        defer { UserDefaults.standard.set(avant, forKey: Sante.cleRetraits) }
        UserDefaults.standard.set(["2026-12-16-mar": Date()], forKey: Sante.cleRetraits)
        XCTAssertEqual(s.uniqueLogId("2026-12-16-mar"), "2026-12-16-mar-2")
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
        XCTAssertEqual(Banner.step(0, xp: 50, reason: nil, records: ["a"]).icone, "star.fill", "les confettis, seulement pour un record")
        XCTAssertEqual(ok.icone, "checkmark")
        XCTAssertFalse(Banner.exercise("Développé", state: "ok").party, "un exercice : petite fête")
        XCTAssertTrue(none.detail.contains("trop vite"))
    }
}

/// Volume par muscle (méthode fractionnelle) et couverture du programme de départ
final class VolumeTests: XCTestCase {
    func testFractionalSets() {
        let d = Day(id: "lun", name: "Lundi", short: "Lun", title: "Haut 1", upper: false,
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
