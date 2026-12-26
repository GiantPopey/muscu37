import XCTest
@testable import Muscu37

/// Flamme sur 7 jours glissants, danger et rattrapage, glaçons, pauses, décharge, bonus et plafond d'XP, table des niveaux.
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
    /// Séances aux jours donnés (comptés depuis lundi 2 novembre 2026)
    private func jours(_ js: [Int]) -> [LogItem] { js.map { seance(0, $0) } }
    private func serie(_ logs: [LogItem], _ now: Date, achats: [Date] = [], decharges: [String] = [], absences: [Absence] = []) -> Serie {
        Series.compute(logs, absences: absences, achats: achats, decharges: decharges, now: now, prevues: { l in l.entries.count }, cal: cal)
    }

    func testDeuxSeancesSurSeptJoursAllument() {
        let s = serie(jours([0, 3]), instant(0, 3))
        XCTAssertEqual(s.etat, .normale)
        XCTAssertEqual(s.jours, 4, "du lundi au jeudi")
        XCTAssertEqual(s.depuis, D.date(jour(0, 0)), "allumée depuis la 1re séance")
        XCTAssertEqual(s.sept, 2)
        XCTAssertEqual(s.echeance, D.date(jour(0, 7)), "lundi suivant : la séance du lundi sort de la fenêtre")
        XCTAssertEqual(s.manque, 1)
        XCTAssertEqual(serie(jours([0, 3]), instant(0, 5)).jours, 6, "+1 par jour")
        XCTAssertEqual(SerieFete.entre(serie(jours([0]), instant(0, 3)), s)?.titre, L("Flamme allumée"))
    }

    func testDimancheEtLundiSuffisent() {
        // Cas réel : la séance du dimanche et celle du lundi ne sont plus coupées par la semaine calendaire
        let s = serie(jours([6, 7]), instant(0, 7))
        XCTAssertEqual(s.etat, .normale)
        XCTAssertEqual(s.jours, 2)
    }

    func testEteinteAvecUneSeanceDonneSaDateLimite() {
        // Cas réel : une seule séance (dimanche) ; la suivante doit venir avant samedi pour l'allumer
        let s = serie(jours([6]), instant(0, 8))
        XCTAssertEqual(s.etat, .eteinte)
        XCTAssertEqual(s.echeance, D.date(jour(0, 12)))
        XCTAssertTrue(RappelSerie.moments(s, now: instant(0, 8), cal: cal).isEmpty, "éteinte : pas de rappel")
        XCTAssertNil(serie(jours([0, 3, 9, 12]), instant(0, 17)).echeance, "séance d'avant l'extinction : ne compte plus")
        XCTAssertNil(serie(jours([6]), instant(0, 13)).echeance, "plus aucune séance sur 7 jours")
    }

    func testUneSeanceParJour() {
        XCTAssertEqual(serie([seance(0, 3), seance(0, 3, etapes: 2, faites: 2)], instant(0, 3)).etat, .eteinte)
    }

    func testDangerPuisRattrapageD3() {
        let d = serie(jours([0, 3]), instant(0, 8))
        XCTAssertEqual(d.etat, .faible, "la flamme a décroché : en danger 2 jours")
        XCTAssertEqual(d.echeance, D.date(jour(0, 9)))
        XCTAssertTrue(d.sansFilet, "aucun glaçon ensuite")
        // Une séance la sauve, ne compte que pour la période ratée : 2 nouvelles séances dans les 7 jours
        let r = serie(jours([0, 3, 9]), instant(0, 9))
        XCTAssertEqual(r.etat, .normale)
        XCTAssertEqual(r.frise[23], .rattrapage, "mardi de la semaine en cours")
        XCTAssertEqual(r.manque, 2)
        XCTAssertEqual(r.echeance, D.date(jour(0, 16)))
        XCTAssertEqual(SerieFete.entre(d, r)?.titre, L("Flamme sauvée"))
        // Une seule nouvelle séance : la flamme s'éteint
        let e = serie(jours([0, 3, 9, 12]), instant(0, 17))
        XCTAssertEqual(e.etat, .braise)
        XCTAssertEqual(e.jours, 0)
        XCTAssertEqual(e.record, 16)
        XCTAssertNil(e.depuis)
    }

    func testRattrapageUneFoisSur14JoursD2() {
        let logs = jours([0, 3, 9, 11, 13])
        let s = serie(logs, instant(0, 14))
        XCTAssertEqual(s.echeance, D.date(jour(0, 18)))
        XCTAssertTrue(s.sansFilet, "rattrapage utilisé il y a moins de 14 jours, aucun glaçon : en rouge la veille")
        XCTAssertEqual(serie(logs, instant(0, 19)).etat, .braise, "pas de 2e rattrapage : éteinte directement")
    }

    func testGlaconCinqJoursEtUnSeulParArretD1() {
        let logs = jours([0, 3, 9, 11, 13])
        let g = serie(logs, instant(0, 19), achats: [instant(0, 1)])
        XCTAssertEqual(g.etat, .glace)
        XCTAssertEqual(g.echeance, D.date(jour(0, 23)), "5 jours de protection")
        XCTAssertEqual(g.jours, 19, "glacée : la flamme ne grandit pas")
        let fin = serie(logs, instant(0, 25), achats: [instant(0, 1), instant(0, 1)])
        XCTAssertEqual(fin.etat, .braise, "un seul glaçon par arrêt")
        XCTAssertEqual(fin.glacons, 1)
        // Une séance pendant le glaçon la rallume
        let r = serie(logs + jours([21]), instant(0, 21), achats: [instant(0, 1)])
        XCTAssertEqual(r.etat, .normale)
        XCTAssertEqual(r.manque, 2)
        XCTAssertEqual(SerieFete.entre(g, r)?.titre, L("Flamme rallumée"))
    }

    func testAbsenceEtDechargeMettentEnPause() {
        let abs = Absence(start: jour(0, 4), end: jour(0, 10), kind: "vacances")
        let a = serie(jours([0, 3]), instant(0, 11), absences: [abs])
        XCTAssertEqual(a.etat, .normale)
        XCTAssertEqual(a.jours, 5, "les jours d'absence ne comptent pas")
        XCTAssertEqual(a.echeance, D.date(jour(0, 14)))
        XCTAssertEqual(a.frise[18], .pause, "vendredi de la semaine d'avant")
        let d = serie(jours([0, 3]), instant(0, 11), decharges: [jour(1, 0)])
        XCTAssertEqual(d.etat, .normale)
        XCTAssertEqual(d.jours, 7)
        XCTAssertEqual(serie(jours([0, 3]), instant(0, 11)).etat, .braise, "sans pause : éteinte")
    }

    func testDechargeProposeeTous84Jours() {
        let logs = jours(Array(stride(from: 0, through: 85, by: 2)))
        let s = serie(logs, instant(0, 85))
        XCTAssertEqual(s.jours, 86)
        XCTAssertEqual(s.dechargeProposee, jour(0, 91), "le lundi suivant")
        XCTAssertNil(serie(logs, instant(0, 85), decharges: [jour(0, 91)]).dechargeProposee)
        XCTAssertNil(serie(logs, instant(0, 82)).dechargeProposee)
    }

    func testFlammeDoreeEtGlaconsGagnes() {
        XCTAssertEqual(serie(jours([0, 1, 2, 3, 8]), instant(0, 8)).etat, .halo, "4 séances la semaine dernière")
        XCTAssertEqual(serie(jours([0, 2, 4, 7, 9, 11, 14]), instant(0, 14)).glacons, 1, "2 semaines à 3 séances : un glaçon")
    }

    func testPaliersEnJours() {
        let a = serie(jours(Array(stride(from: 0, through: 20, by: 2))), instant(0, 20))
        XCTAssertEqual(a.jours, 21)
        XCTAssertEqual(a.palier, 0)
        XCTAssertEqual(a.taille, 2)
        let b = serie(jours(Array(stride(from: 0, through: 21, by: 2))), instant(0, 21))
        XCTAssertEqual(b.palier, 1, "22e jour : flamme rouge")
        XCTAssertEqual(b.taille, 0)
        let l = serie(jours(Array(stride(from: 0, through: 369, by: 2))), instant(0, 369))
        XCTAssertGreaterThanOrEqual(l.jours, Series.legendaire)
        XCTAssertEqual(l.palier, 17)
    }

    func testRappelsLaVeilleEtLeJourJ() {
        let s = serie(jours([0, 3]), instant(0, 4))
        let m = RappelSerie.moments(s, now: instant(0, 4), cal: cal)
        XCTAssertEqual(m.map(\.0), ["veille", "jour"])
        XCTAssertEqual(m.first?.1, cal.date(bySettingHour: 19, minute: 3, second: 0, of: D.date(jour(0, 6))))
        XCTAssertTrue(RappelSerie.moments(serie([], instant(0, 4)), now: instant(0, 4), cal: cal).isEmpty, "pas de flamme : pas de rappel")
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

    func testTableDesNiveauxC() {
        XCTAssertEqual(Rewards.xpAt(level: 1), 0)
        XCTAssertEqual(Rewards.cost(1), 300)
        XCTAssertEqual(Rewards.cost(2), 310)
        XCTAssertEqual(Rewards.cost(100), 5_145)
        // Chaque niveau demande plus que le précédent, et l'écart grandit
        for n in 1..<99 {
            XCTAssertGreaterThan(Rewards.cost(n + 1), Rewards.cost(n), "niveau \(n)")
            // (arrondi à l'XP près : l'écart peut perdre 1 d'un niveau à l'autre)
            XCTAssertGreaterThanOrEqual(Rewards.cost(n + 2) - Rewards.cost(n + 1), Rewards.cost(n + 1) - Rewards.cost(n) - 1, "niveau \(n)")
        }
        XCTAssertEqual(Rewards.xpAt(level: 101), 208_001, "≈ 208 000 XP au bout du niveau 100")
        // Champion (niveau 40) en ≈ 26 semaines au plafond
        XCTAssertEqual(Double(Rewards.xpAt(level: 40)) / Double(Series.plafondSemaine), 26.4, accuracy: 0.1)
    }

    func testAllerRetourDeLExport() {
        let a = Store()
        a.data = DataFile()
        var logs = Store.seancesDeTest(jours: 40).enumerated().filter { $0.offset % 3 == 0 }.map(\.element)
        logs[2].entries[0].fast = true
        logs[3].start = Date().addingTimeInterval(-20 * 86_400)
        a.data.logs = logs
        a.data.achatsGlacons = [Date().addingTimeInterval(-10 * 86_400)]
        a.data.decharges = [Series.cle(Date().addingTimeInterval(-30 * 86_400))]
        a.data.ramps = ["rowing|37": Ramp(target: 40, inc: 2.5, since: "2026-11-02")]
        let json = a.exportJSON([.seances])
        let b = Store()
        b.data = DataFile()
        XCTAssertEqual(b.importJSON(json), logs.count)
        XCTAssertEqual(b.serie, a.serie, "même flamme")
        XCTAssertEqual(b.progression.xp, a.progression.xp, "mêmes XP")
        XCTAssertEqual(b.data.ramps, a.data.ramps)
        _ = b.importJSON(json)
        XCTAssertEqual(b.data.achatsGlacons.count, 1, "import sans doublon")
        XCTAssertEqual(b.data.decharges.count, 1)
    }

    /// Un achat peut faire baisser le niveau, jamais le rang : il faut 300 XP gagnés dans le rang
    func testAchatDeGlaconNeFaitJamaisPerdreDeRang() {
        let s = Store()
        s.data = DataFile()
        var p = Progression()
        p.xp = 299
        XCTAssertFalse(s.peutAcheterGlacon(p, Serie()))
        p.xp = 440; p.level = 2
        XCTAssertTrue(s.peutAcheterGlacon(p, Serie()), "rang 1 : le niveau peut baisser")
        // Début du rang 2, puis 300 XP plus loin
        p.level = Ranks.list[1].from
        p.xp = Rewards.xpAt(level: p.level) + 299
        XCTAssertFalse(s.peutAcheterGlacon(p, Serie()))
        p.xp += 1
        XCTAssertTrue(s.peutAcheterGlacon(p, Serie()))
    }

    func testFlammeFormeEtPaliers() {
        XCTAssertEqual(Flamme.paliers.count, 18)
        XCTAssertEqual(Flamme.formes.count, 4)
        for f in Flamme.formes {
            // M + n × C : 1 + 3n points
            XCTAssertEqual(f.pts.count, 1 + 3 * f.cmd.filter { $0 == "C" }.count)
        }
    }

    /// Une notification par situation, dans le ton choisi ; « Prendre un glaçon » seulement si l'achat est possible et utile
    func testTexteDesRappelsDeFlamme() {
        var s = Serie()
        s.jours = 31; s.etat = .normale
        func t(_ id: String = "jour", _ ton: String = "taquin", achat: Bool = true) -> (titre: String, corps: String, boutons: Bool) { RappelSerie.texte(s, id, tone: ton, achat: achat) }
        XCTAssertEqual(t().titre, L("Ta flamme"), "le rattrapage reste : rien ne s'éteint ce soir")
        XCTAssertFalse(t().boutons)
        s.sansFilet = true
        XCTAssertEqual(t().titre, L("Ta flamme s'éteint ce soir"))
        XCTAssertEqual(t("veille").titre, L("Ta flamme s'éteint demain soir"))
        XCTAssertTrue(t().boutons)
        XCTAssertFalse(t(achat: false).boutons)
        XCTAssertEqual(Set(["gentil", "taquin", "coach"].map { t("jour", $0).corps }).count, 3)
        s.manque = 2
        XCTAssertTrue(t("veille").corps.contains("2"), "une seule séance ne suffirait pas")
        XCTAssertTrue(t().corps.contains("2"))
        XCTAssertFalse(t(achat: false).boutons)
        s.manque = 1
        s.etat = .faible; s.glacons = 1
        XCTAssertEqual(t().titre, L("Ta flamme est protégée"))
        s.etat = .glace
        XCTAssertEqual(t().titre, L("Ta flamme s'éteint ce soir"), "un seul glaçon par arrêt")
        XCTAssertFalse(t().boutons)
    }

    /// 38 dessins en boucle, posés sur la même base que la flamme immobile
    func testFlammeAnimee() throws {
        XCTAssertEqual(FlammeAnim.dessins.count, 38)
        let fixe = Flamme.path(Flamme.formes[0]).boundingRect
        for d in FlammeAnim.dessins {
            XCTAssertEqual(d.fixes.count, 3)
            XCTAssertEqual(d.corps.boundingRect.maxY, fixe.maxY, accuracy: 6)
            XCTAssertTrue(CGRect(x: 20, y: -30, width: 340, height: 520).contains(d.corps.boundingRect), "\(d.corps.boundingRect)")
        }
        let a = try XCTUnwrap(FlammeAnim.dessin(t: 0, plafond: -200)), b = try XCTUnwrap(FlammeAnim.dessin(t: 38 / FlammeAnim.parSeconde, plafond: -200))
        XCTAssertEqual(a.corps, b.corps, "boucle parfaite")
        XCTAssertNotEqual(a.corps, FlammeAnim.dessin(t: 1, plafond: -200)?.corps)
        XCTAssertTrue(FlammeAnim.lire([]).isEmpty)
    }
}
