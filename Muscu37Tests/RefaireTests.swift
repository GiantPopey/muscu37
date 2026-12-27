import XCTest
@testable import Muscu37

/// 2.16.1 : refaire une étape déjà notée
@MainActor
final class RefaireTests: XCTestCase {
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

    /// Refaire une étape (26/12) : l'ancien résultat reste tant que la nouvelle n'est pas terminée, les XP ne comptent qu'une fois
    func testRefaireUneEtape() throws {
        let day = P.day("lun"), b = day.blocks("A")[1], e = CoachEngine.shared, ui = UIState(), cles = b.ex.map { $0 + "|37" }
        var d = Draft()
        d.started = Date().addingTimeInterval(-1200)
        for x in b.ex { d.kg[x + "|37"] = 20; d.res[x + "|37"] = ExRes(state: "ok", feel: 1) }
        d.times = [TimeMark(b: 1, x: b.ex[0], l: "3", w: true, warm: false, s: Date().addingTimeInterval(-900), e: Date().addingTimeInterval(-870), i: 0)]
        d.rewarded = [1]
        s.setDraft(d, "lun", "A")
        defer { if e.active { e.quit() } }
        launchCoach(store: s, ui: ui, day: day, week: "A", block: 1)
        XCTAssertTrue(e.refaite)
        XCTAssertEqual(e.at, 0, "elle repart du début")
        XCTAssertNil(s.draft("lun", "A").res[cles[0]])
        XCTAssertEqual(s.draft("lun", "A").rewarded, [1], "XP déjà gagnés : une seule fois")
        // Charge changée puis étape abandonnée : l'ancienne réussite garde sa charge
        var plus = s.draft("lun", "A")
        plus.kg[cles[0]] = 25
        s.setDraft(plus, "lun", "A")
        e.abandonnerEtape(garder: false)
        XCTAssertEqual(s.draft("lun", "A").kg[cles[0]], 20)
        XCTAssertEqual(s.draft("lun", "A").res[cles[0]]?.feel, 1, "abandonnée : l'ancien résultat revient")
        XCTAssertEqual(s.draft("lun", "A").times.filter { $0.b == 1 && $0.w }.count, 1)
        // Séance terminée au milieu : l'ancien résultat est enregistré
        launchCoach(store: s, ui: ui, day: day, week: "A", block: 1)
        e.quit()
        let relu = try JSONDecoder().decode(Draft.self, from: JSONEncoder().encode(s.draft("lun", "A")))
        XCTAssertEqual(relu.avant?.block, 1, "gardé dans la sauvegarde")
        let l = try XCTUnwrap(s.finishSession(day: day, week: "A"))
        XCTAssertEqual(l.entries.filter { $0.step == 1 }.map(\.result), ["ok", "ok"])
    }

    /// Notée à la main pendant qu'on la refait : c'est le nouveau résultat qui compte
    func testNoteeALaMainPendantQuOnLaRefait() throws {
        let day = P.day("lun"), b = day.blocks("A")[1]
        var d = Draft()
        d.started = Date().addingTimeInterval(-1200)
        for x in b.ex { d.kg[x + "|37"] = 20; d.res[x + "|37"] = ExRes(state: "ok") }
        s.setDraft(d, "lun", "A")
        s.refaireEtape(day: day, week: "A", block: 1)
        d = s.draft("lun", "A")
        for x in b.ex { d.res[x + "|37"] = ExRes(state: "part", last: [5, 4]) }
        s.setDraft(d, "lun", "A")
        let l = try XCTUnwrap(s.finishSession(day: day, week: "A"))
        XCTAssertEqual(l.entries.filter { $0.step == 1 }.map(\.result), ["part", "part"])
    }

    /// Étape 2 retirée en pleine séance : les séries et l'XP de l'étape 3 la suivent à sa nouvelle place
    func testRetirerUneEtapeGardeLesAutres() {
        let b = P.day("lun").blocks("A"), garde = b[2].ex
        var d = Draft()
        d.started = Date().addingTimeInterval(-1200)
        d.times = [TimeMark(b: 1, x: b[1].ex[0], l: "3", w: true, warm: false, s: Date().addingTimeInterval(-900), e: Date().addingTimeInterval(-870), i: 0),
                   TimeMark(b: 2, x: garde[0], l: "3", w: true, warm: false, s: Date().addingTimeInterval(-600), e: Date().addingTimeInterval(-570), i: 0)]
        d.rewarded = [2]
        s.setDraft(d, "lun", "A")
        s.editer("lun", week: "A") { p, date in for x in b[1].ex { Edition.retirer(x, de: b[1].id, &p, jour: date) } }
        let apres = P.day("lun").blocks("A")
        XCTAssertEqual(apres.count, b.count - 1)
        XCTAssertEqual(apres[1].ex, garde)
        XCTAssertEqual(s.draft("lun", "A").times.map(\.b), [1])
        XCTAssertEqual(s.draft("lun", "A").times.first?.x, garde[0])
        XCTAssertEqual(s.draft("lun", "A").rewarded, [1])
    }
}
