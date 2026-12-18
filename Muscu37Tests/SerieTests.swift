import XCTest
@testable import Muscu37

/// Série de semaines, glaçons, rattrapage, décharge, bonus et plafond d'XP, seuils des rangs.
final class SerieTests: XCTestCase {
    private let cal: Calendar = {
        var c = Calendar(identifier: .iso8601)
        c.timeZone = .current
        return c
    }()
    /// Lundi 2 novembre 2026
    private let lundi0 = "2026-11-02"

    private func jour(_ semaine: Int, _ j: Int) -> String {
        D.string(cal.date(byAdding: .day, value: semaine * 7 + j, to: D.date(lundi0))!)
    }
    private func instant(_ semaine: Int, _ j: Int, _ h: Int = 12) -> Date {
        cal.date(bySettingHour: h, minute: 0, second: 0, of: D.date(jour(semaine, j)))!
    }
    private func seance(_ semaine: Int, _ j: Int, etapes: Int = 1, faites: Int = 1) -> LogItem {
        let e = (0..<etapes).map { i in Entry(ex: "rowing", fmt: "37", kg: 25, ok: i < faites, step: i, res: i < faites ? "ok" : "skip") }
        return LogItem(id: jour(semaine, j) + "-s\(semaine)-\(j)", date: jour(semaine, j), day: "x", week: "A", entries: e)
    }
    /// Semaines 0…n-1 avec `parSemaine` séances (lundi, mercredi, vendredi, samedi)
    private func semaines(_ n: Int, _ parSemaine: Int) -> [LogItem] {
        (0..<n).flatMap { w in [0, 2, 4, 5].prefix(parSemaine).map { seance(w, $0) } }
    }
    private func serie(_ logs: [LogItem], _ now: Date, achats: [Date] = [], decharges: [String] = [], absences: [Absence] = []) -> Serie {
        Series.compute(logs, absences: absences, achats: achats, decharges: decharges, now: now, prevues: { l in l.entries.count }, cal: cal)
    }

    func testDeuxSeancesParSemaineGardentLaSerie() {
        let s = serie(semaines(3, 2), instant(3, 3))
        XCTAssertEqual(s.semaines, 3)
        XCTAssertEqual(s.etat, .faible, "2 séances la semaine dernière : la flamme vacille")
        XCTAssertEqual(s.palier, 0)
        XCTAssertEqual(s.taille, 2)
        // La semaine en cours compte dès sa 2e séance
        let t = serie(semaines(3, 2) + [seance(3, 0), seance(3, 1)], instant(3, 2))
        XCTAssertEqual(t.semaines, 4)
        XCTAssertEqual(t.palier, 1, "4e semaine : palier rouge")
        XCTAssertEqual(t.taille, 0)
    }

    func testSeanceValideAvecLaMoitieDesEtapes() {
        XCTAssertTrue(Series.valide(seance(0, 0, etapes: 4, faites: 2), prevues: { $0.entries.count }))
        XCTAssertFalse(Series.valide(seance(0, 0, etapes: 4, faites: 1), prevues: { $0.entries.count }))
        XCTAssertFalse(Series.valide(seance(0, 0, etapes: 2, faites: 0), prevues: { $0.entries.count }))
        // Deux séances à moitié ratées ne gardent pas la série
        let logs = semaines(2, 2) + [seance(2, 0, etapes: 4, faites: 1), seance(2, 2, etapes: 4, faites: 1)]
        XCTAssertEqual(serie(logs, instant(3, 4)).semaines, 0)
    }

    func testSemaineManqueeCasseLaSerieApresMardi() {
        let logs = semaines(3, 2) + [seance(3, 0)]
        XCTAssertEqual(serie(logs, instant(4, 3)).semaines, 0, "mercredi : trop tard pour rattraper")
        XCTAssertEqual(serie(logs, instant(4, 3)).etat, .eteinte)
    }

    func testBraiseRattrapableJusquAuMardiSoir() {
        let logs = semaines(3, 2) + [seance(3, 0)]
        let s = serie(logs, instant(4, 0))
        XCTAssertEqual(s.etat, .braise)
        XCTAssertEqual(s.semaines, 3, "la série à sauver reste affichée")
        XCTAssertEqual(s.rattrapageAvant, cal.date(byAdding: .day, value: 2, to: D.date(jour(4, 0))))
        // Une séance le mardi rallume la série : elle compte pour la semaine manquée, pas pour la semaine en cours
        let r = serie(logs + [seance(4, 1)], instant(4, 3))
        XCTAssertEqual(r.semaines, 4)
        XCTAssertEqual(r.cetteSemaine, 0)
        XCTAssertNotEqual(r.etat, .braise)
    }

    func testGlaconGagneSauveUneSemaine() {
        // 2 semaines à 3 séances : 1 glaçon gagné
        let logs = semaines(2, 3) + semaines(1, 0)
        XCTAssertEqual(serie(logs, instant(2, 3)).glacons, 1)
        let s = serie(logs, instant(3, 3))
        XCTAssertEqual(s.semaines, 2, "semaine 3 manquée, sauvée par le glaçon")
        XCTAssertEqual(s.glacons, 0)
        XCTAssertEqual(s.etat, .glace)
    }

    func testGlaconAcheteEtReserveLimitee() {
        let logs = semaines(2, 2)
        let s = serie(logs, instant(3, 3), achats: [instant(1, 1), instant(1, 2), instant(1, 3)])
        XCTAssertEqual(s.glacons, 1, "3 achetés, au plus 2 en réserve, 1 utilisé pour la semaine 2")
        XCTAssertEqual(s.semaines, 2)
    }

    func testAbsenceEtDechargeProtegentLaSerie() {
        // Semaine 2 manquée, semaine 3 : séances le mercredi et le jeudi (trop tard pour rattraper)
        let logs = semaines(2, 2) + [seance(3, 2), seance(3, 3)]
        let abs = Absence(start: jour(2, 0), end: jour(2, 4), kind: "vacances")
        XCTAssertEqual(serie(logs, instant(3, 4), absences: [abs]).semaines, 3, "semaine d'absence : la série tient sans grandir")
        XCTAssertEqual(serie(logs, instant(3, 4), decharges: [jour(2, 0)]).semaines, 3)
        XCTAssertEqual(serie(logs, instant(3, 4)).semaines, 1, "sans protection : la série repart de zéro")
    }

    func testDechargeProposeeToutesLes12Semaines() {
        let s = serie(semaines(12, 2), instant(12, 1))
        XCTAssertEqual(s.semaines, 12)
        XCTAssertEqual(s.dechargeProposee, jour(12, 0))
        XCTAssertNil(serie(semaines(12, 2), instant(12, 1), decharges: [jour(12, 0)]).dechargeProposee)
        XCTAssertNil(serie(semaines(11, 2), instant(11, 1)).dechargeProposee)
    }

    func testHaloApresQuatreSeancesEtLegendaire() {
        XCTAssertEqual(serie(semaines(2, 4), instant(2, 1)).etat, .halo)
        let l = serie(semaines(52, 2), instant(52, 1))
        XCTAssertEqual(l.semaines, 52)
        XCTAssertEqual(l.palier, 17)
    }

    func testRappelDuSamediSeulementSIlManqueDesSeances() {
        let s = serie(semaines(2, 2) + [seance(2, 0)], instant(2, 2))
        let m = RappelSerie.moments(s, absente: false, now: instant(2, 2), cal: cal)
        XCTAssertEqual(m.map(\.0), ["samedi"])
        XCTAssertEqual(m.first?.1, cal.date(bySettingHour: 19, minute: 3, second: 0, of: D.date(jour(2, 5))))
        let ok = serie(semaines(2, 2) + [seance(2, 0), seance(2, 1)], instant(2, 2))
        XCTAssertTrue(RappelSerie.moments(ok, absente: false, now: instant(2, 2), cal: cal).isEmpty)
        XCTAssertTrue(RappelSerie.moments(s, absente: true, now: instant(2, 2), cal: cal).isEmpty)
    }

    func testBonusDeSemaineEtPlafond() {
        // 4 séances de 40 XP : 160 + bonus 250
        let quatre = (0..<4).map { seance(0, $0) }
        XCTAssertEqual(Rewards.compute(quatre, prevues: { $0.entries.count }).xp, 160 + 250)
        // 3 séances : bonus 100
        XCTAssertEqual(Rewards.compute(Array(quatre.prefix(3)), prevues: { $0.entries.count }).xp, 120 + 100)
        // Une semaine très chargée : 1000 XP au plus, bonus compris
        let grosses = (0..<6).map { seance(0, $0, etapes: 8, faites: 8) }
        XCTAssertEqual(Rewards.compute(grosses, prevues: { $0.entries.count }).xp, 1000)
        // Un glaçon acheté coûte 300 XP
        XCTAssertEqual(Rewards.compute(grosses, glaconsAchetes: 1, prevues: { $0.entries.count }).xp, 700)
    }

    func testSeuilsDesRangsAuRythmeMaximal() {
        XCTAssertEqual(Rewards.xpAt(level: 1), 0)
        XCTAssertEqual(Rewards.xpAt(level: 4), 1_000, "Apprenti en 1 semaine")
        XCTAssertEqual(Rewards.xpAt(level: 7), 3_000)
        XCTAssertEqual(Rewards.xpAt(level: 40), 52_000, "Champion en 1 an")
        XCTAssertEqual(Rewards.xpAt(level: 60), 104_000, "Légende en 2 ans")
        XCTAssertEqual(Rewards.xpAt(level: 80), 156_000, "Titan en 3 ans au plus tôt")
        XCTAssertGreaterThanOrEqual(Double(Rewards.xpAt(level: 80)) / Double(Series.plafondSemaine), 156)
        // Niveaux réguliers dans un rang, toujours croissants
        for n in 1..<100 { XCTAssertGreaterThan(Rewards.xpAt(level: n + 1), Rewards.xpAt(level: n), "niveau \(n)") }
        XCTAssertLessThanOrEqual(abs(Rewards.cost(4) - Rewards.cost(5)), 1, "niveaux réguliers dans un rang")
    }

    func testAchatDeGlaconNeFaitJamaisPerdreDeNiveau() {
        let s = Store()
        s.data = DataFile()
        s.data.logs = (0..<4).map { seance(0, $0) }   // 410 XP : niveau 2 (333), 77 XP dans le niveau
        XCTAssertFalse(s.peutAcheterGlacon())
        XCTAssertFalse(s.acheterGlacon())
        XCTAssertTrue(s.data.achatsGlacons.isEmpty)
    }

    func testFeteApresLaSeanceQuiGardeLaSemaine() {
        let base = semaines(2, 2) + [seance(2, 0)]
        let avant = serie(base, instant(2, 3)), apres = serie(base + [seance(2, 3)], instant(2, 3))
        XCTAssertEqual(SerieFete.entre(avant, apres)?.titre, String(localized: "\(3) semaine(s) d'affilée"))
        XCTAssertNil(SerieFete.entre(apres, apres), "3e séance : pas de nouvel écran de série")
        // 4e semaine : nouvelle couleur
        let b4 = semaines(3, 2) + [seance(3, 0)]
        XCTAssertEqual(SerieFete.entre(serie(b4, instant(3, 3)), serie(b4 + [seance(3, 3)], instant(3, 3)))?.titre, L("Nouvelle couleur"))
        // Braise rallumée le mardi
        let br = semaines(3, 2) + [seance(3, 0)]
        XCTAssertEqual(SerieFete.entre(serie(br, instant(4, 1)), serie(br + [seance(4, 1)], instant(4, 1)))?.titre, L("Série rallumée"))
    }

    func testFlammeFormeEtPaliers() {
        XCTAssertEqual(Flamme.paliers.count, 18)
        XCTAssertEqual(Flamme.formes.count, 4)
        for f in Flamme.formes {
            XCTAssertEqual(f.pts.count, f.poids.count)
            // M + n × C : 1 + 3n points
            XCTAssertEqual(f.pts.count, 1 + 3 * f.cmd.filter { $0 == "C" }.count)
            // Au repos, la forme est exactement celle validée
            XCTAssertEqual(Flamme.path(f, t: 0, amp: 0).boundingRect, Flamme.path(f, t: 3, amp: 0).boundingRect)
        }
        // La base ne bouge pas : le point de départ du contour (bas de la flamme) reste fixe
        let base = Flamme.formes[0]
        XCTAssertTrue(base.poids[0].isEmpty)
        // Les pointes bougent
        XCTAssertNotEqual(Flamme.path(base, t: 1, amp: 1).boundingRect, Flamme.path(base, t: 0, amp: 0).boundingRect)
    }
}
