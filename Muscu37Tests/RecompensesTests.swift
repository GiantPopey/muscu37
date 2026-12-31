import AVFoundation
import SwiftUI
import XCTest
@testable import Muscu37

/// Fin de séance, nouveau niveau, disque et défi de la semaine
extension ImagesTests {
    private func seance(_ jours: Int, kg: Double = 20, id: String? = nil, warm: Int? = nil) -> LogItem {
        let d = Date().addingTimeInterval(Double(jours) * 86_400), blocs = P.day("lun").blocks("A")
        var l = LogItem(id: id ?? "r\(jours)", date: D.string(d), day: "lun", week: "A", entries: blocs.enumerated().flatMap { i, b in
            b.ex.map { Entry(ex: $0, fmt: P.fmt(b, upper: true, week: "A"), kg: kg, ok: true, step: i, res: "ok") }
        })
        l.start = d; l.end = d.addingTimeInterval(3600); l.warm = warm
        return l
    }

    func testBilanDeSeance() throws {
        let l = seance(0, kg: 22.5)
        s.data.logs = [seance(-30), l]
        let b = try XCTUnwrap(s.bilan(l)), n = P.day("lun").blocks("A").count
        XCTAssertEqual(b.gain, b.lignes.reduce(0) { $0 + $1.xp }, "Les lignes font le total")
        XCTAssertEqual(b.lignes.first?.xp, n * Rewards.stepXP)
        XCTAssertEqual(b.lignes.count, 3, "Étapes, tout réussi, records")
        XCTAssertEqual(FinSeanceView.compte(b.lignes, 0), 0)
        XCTAssertEqual(FinSeanceView.compte(b.lignes, 60), Double(b.gain), accuracy: 0.01)
        XCTAssertNil(s.bilan(LogItem(id: "vide", date: Store.today(), day: "lun", week: "A", entries: [])), "Rien gagné : pas d'écran")
    }

    func testFinDeSeance() throws {
        var a = Progression(), p = Progression()
        a.xp = 6_000; a.level = 13; a.levelStart = 5_840; a.levelEnd = 6_310
        p = a; p.xp = 6_270
        let lignes = [BilanXP.Ligne(nom: String(localized: "\(6) étapes"), xp: 120), .init(nom: String(localized: "\(6) étapes toutes réussies"), xp: 120), .init(nom: L("1 record"), xp: 30)]
        verifier(try fige(FinSeanceView(bilan: BilanXP(id: "x", titre: P.day("lun").titleL, lignes: lignes, avant: a, apres: p, flamme: 13)) {}), "fin-seance")
        p.xp = 6_400; p.level = 14
        XCTAssertTrue(BilanXP(id: "x", titre: "", lignes: lignes, avant: a, apres: p, flamme: nil).niveauAtteint)
    }

    /// La barre à trois moments : disques en route, en haut (la flamme vient de changer), retombée
    func testBarreChargee() throws {
        let v = VStack(spacing: 0) {
            ForEach([1.05, 1.98, 60.0], id: \.self) { t in
                Canvas { ctx, _ in
                    var g = ctx
                    g.translateBy(x: 0, y: 90)
                    BarreChargee.dessiner(g, largeur: 393, t: t, jours: 13, avant: 12)
                }
                .frame(height: 284).background(T.accent)
            }
        }
        verifier(try fige(v), "barre-chargee")
        XCTAssertEqual(BarreChargee.secousse(60, barre: true), 0, accuracy: 0.001, "tout s'arrête")
        XCTAssertEqual(BarreChargee.claque(60), 1, accuracy: 0.001)
    }

    func testSonDeFin() throws {
        let seul = try XCTUnwrap(SoundKit.wav("xp-1")), deux = try XCTUnwrap(SoundKit.melange([(0, "xp-1"), (1, "xp-2")]))
        XCTAssertEqual(deux.count, seul.count + 22050 * 2, "le second commence une seconde plus tard, sans allonger davantage")
        XCTAssertNoThrow(try AVAudioPlayer(data: deux))
        XCTAssertNil(SoundKit.melange([(0, "absent")]))
        for nom in ["xp-3", "xp-4", "fin-barre", "fin-total"] { XCTAssertNotNil(SoundKit.wav(nom), nom) }
    }

    func testNouveauNiveau() throws {
        var ferme = false
        for (nom, e, t) in [("niveau-tourne", RewardEvent(avant: 13, level: 14), 0.85), ("niveau-plein", RewardEvent(avant: 13, level: 14), 3.4),
                            ("rang-fissure", RewardEvent(avant: 14, level: 15, newRank: 5), 1.4), ("rang-explose", RewardEvent(avant: 14, level: 15, newRank: 5), 2.1),
                            ("rang-personnage", RewardEvent(avant: 14, level: 15, newRank: 5), 7.0)] {
            let x = try fige(NouveauNiveauView(event: e, onClose: { ferme = true }, fige: t))
            verifier(x, nom)
            if t > 3 { ferme = false; x.toucher("niveau-continuer"); XCTAssertTrue(ferme) }
            x.fermer()
        }
    }

    func testDisqueEtDefi() throws {
        // Milieu de semaine, pour que les trois séances tiennent dedans
        let lundi = Series.lundi(Date()), jour = Int(Date().timeIntervalSince(lundi) / 86_400)
        let logs = (0..<3).map { seance($0 - jour, id: "s\($0)", warm: $0 < 2 ? 300 : nil) }
        s.data.logs = Array(logs.prefix(2))
        s.data.defis = [:]
        s.choisirDefi()
        let k = Series.cle(Date()), defi = try XCTUnwrap(s.data.defis[k])
        // Un conseil d'une séance qui revient trop tard ne fait pas un défi
        if let x = defi.ex {
            let i = P.days.firstIndex { $0.id == s.nextDayId() } ?? 0
            XCTAssertTrue((i..<(i + 3)).contains { n in P.days[n % P.days.count].blocks(n < P.days.count ? s.week : s.week == "A" ? "B" : "A").contains { $0.ex.contains(x) } })
        }
        s.data.logs.append(seance(0, kg: 40, id: "x"))
        s.choisirDefi()
        XCTAssertEqual(s.data.defis[k], defi, "Le défi ne change pas en cours de semaine")
        s.data.logs = logs
        s.data.defis[k] = Defi()
        let g = try XCTUnwrap(s.disqueGagne(logs[2]))
        XCTAssertTrue(g.nouveau && g.semaine.or, "3 séances et 2 échauffements")
        s.data.logs = Array(logs.prefix(2))
        XCTAssertNil(s.disqueGagne(logs[1]))
        // Une charge : tenue sur toutes les séries, jamais après coup
        let e = logs[0].entries[0], d = Defi(ex: e.ex, fmt: e.fmt, de: 17.5, kg: 20)
        XCTAssertTrue(d.reussi(logs))
        XCTAssertFalse(Defi(ex: e.ex, fmt: e.fmt, de: 20, kg: 22.5).reussi(logs))
        var tard = logs[0]
        tard.entries = tard.entries.map { var e = $0; e.late = true; return e }
        XCTAssertFalse(d.reussi([tard]))
        XCTAssertFalse(Defi(ex: e.ex, fmt: e.fmt, de: 1, kg: -5).propre)
    }

    func testDisqueGagne() throws {
        var ferme = false
        let x = try fige(DisqueGagneView(gain: DisqueGagne(semaine: SemaineDisque(id: "2026-12-21", faites: 3, or: true), nouveau: true)) { ferme = true })
        verifier(x, "disque-gagne")
        x.toucher("disque-continuer")
        XCTAssertTrue(ferme)
        x.fermer()
        let grille = LazyVGrid(columns: Array(repeating: GridItem(), count: 4)) { ForEach(44..<52, id: \.self) { DisqueView(numero: $0, or: $0 % 3 == 0) }; DisqueView(numero: 1, vide: true) }
        verifier(try fige(grille.padding(16), hauteur: 330), "disques")
    }

    /// Le pion reste sur la route visible : jamais dans le cercle d'un rang pas encore gagné
    func testPionHorsDuCercle() {
        for w in [375.0, 393, 440] as [CGFloat] {
            let pts = (0..<10).map { CGPoint(x: $0 % 2 == 0 ? w * 0.28 : w * 0.72, y: 130 + CGFloat($0) * 245) }
            let route = RankPath(points: pts).path(in: CGRect(x: 0, y: 0, width: w, height: 2500))
            func pion(_ rang: Int, _ x: Double) -> CGPoint {
                route.trimmedPath(from: 0, to: RankPath.avance(rang: rang, progres: x, points: pts, largeur: w)).currentPoint ?? .zero
            }
            func ecart(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }
            for rang in [1, 2, 9] {
                XCTAssertGreaterThan(ecart(pion(rang, 0), pts[rang - 1]), 97, "sorti de son cercle, rang \(rang)")
                XCTAssertGreaterThan(ecart(pion(rang, 1), pts[rang]), 97, "arrêté avant le suivant, rang \(rang)")
                XCTAssertLessThan(ecart(pion(rang, 0.97), pts[rang]), 130, "mais tout près, rang \(rang)")
            }
            XCTAssertLessThan(ecart(pion(10, 0), pts[9]), 2, "dernier rang : arrivé")
        }
    }
}
