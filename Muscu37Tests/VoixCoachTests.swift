import SwiftUI
import XCTest
@testable import Muscu37

/// Voix du coach : les enregistrements, le choix des phrases, et ce que le coach dit au bon moment
@MainActor
final class VoixCoachTests: XCTestCase {
    private var s: Store { Store.shared }
    private var e: CoachEngine { CoachEngine.shared }
    private let u = UserDefaults.standard
    private var garde = DataFile()
    private var tempo: [String: [Double]] = [:]
    private var reglages: [String: Any?] = [:]
    /// Ce que la voix a dit, dans l'ordre
    private var dit: [[String]] = []

    override func setUp() async throws {
        garde = s.data
        tempo = Tempo.echantillons()
        for k in ["auto37", "voixCoach", "voixEncouragements", "relTone", "sound", "sndCountdown", "sndChoice"] { reglages.updateValue(u.object(forKey: k), forKey: k); u.removeObject(forKey: k) }
        s.data = DataFile()
        s.applyProgram()
        Tempo.remplacer(["poulPecs": [4], "fentesHack": [4]])
        VoixCoach.commencer(day: "", week: "")   // phrases déjà dites : oubliées
        VoixCoach.commencer(day: "x", week: "")
        SoundKit.shared.ecoute = { self.dit.append($0) }
    }
    override func tearDown() async throws {
        SoundKit.shared.ecoute = nil
        if e.active { e.quit() }
        e.finished = nil
        VoixCoach.debutDit = nil
        for (k, v) in reglages { if let v { u.set(v, forKey: k) } else { u.removeObject(forKey: k) } }
        s.data = garde
        s.applyProgram()
        s.save()
        Tempo.remplacer(tempo)
    }

    // MARK: Enregistrements

    func testLes236EnregistrementsExistent() {
        let cles = ["G", "T", "C"].flatMap { t in (1...15).map { t + "\($0)" } } + ["7", "6", "5", "4", "3", "2", "derniere", "jambe-g", "jambe-d", "bras-g", "bras-d", "cote-g", "cote-d", "repos"]
        var n = 0
        for v in [Voix.chloe, .james] { for l in ["fr", "en"] { for c in cles {
            guard let d = VoixCoach.duree(c, v, l) else { XCTFail("\(v) \(l) \(c) manque"); continue }
            XCTAssertTrue((0.3...3.5).contains(d), "\(v) \(l) \(c) : \(d) s")
            n += 1
        } } }
        XCTAssertEqual(n, 236)
    }

    func testClesDuCompteEtDesCotes() {
        XCTAssertEqual([7, 6, 5, 4, 3, 2, 1].map(e.compte), ["7", "6", "5", "4", "3", "2", "derniere"], "jamais « un »")
        XCTAssertEqual(VoixCoach.cote("fentesHack", .gauche), "jambe-g")
        XCTAssertEqual(VoixCoach.cote("elevLat", .droite), "bras-d")
        XCTAssertEqual(VoixCoach.cote("boisCable", .gauche), "cote-g")
        // Enregistrement absent : la voix de l'iPhone prend le relais, sauf pour une phrase
        XCTAssertEqual(VoixCoach.texte("8"), "8")
        for c in ["derniere", "repos", "bras-g", "cote-d"] { XCTAssertNotNil(VoixCoach.texte(c), c) }
        XCTAssertNil(VoixCoach.texte("G1"))
    }

    // MARK: Choix d'une phrase

    func testChoisirUnePhrase() {
        func choix(_ m: VoixCoach.Moment, ton: String = "gentil", derniere: Bool = false, reste: Double = 60, dites: Set<String> = [], durees: [String: Double] = [:]) -> Set<String> {
            var r: Set<String> = []
            _ = VoixCoach.choisir(m, ton: ton, derniere: derniere, reste: reste, dites: dites, duree: { durees[$0] ?? 2 }, hasard: { r = Set($0); return $0.first })
            return r
        }
        func cles(_ t: String, _ n: ClosedRange<Int>) -> Set<String> { Set(n.map { t + "\($0)" }) }
        XCTAssertEqual(choix(.debut), cles("G", 1...6))
        XCTAssertEqual(choix(.repos, ton: "taquin"), cles("T", 7...12))
        XCTAssertEqual(choix(.fin, ton: "coach"), cles("C", 7...15))
        XCTAssertEqual(choix(.debut, ton: "inconnu"), cles("T", 1...6))
        // Dernière étape : rien qui annonce une suite
        for (t, non) in [("gentil", ["G13", "G15"]), ("taquin", ["T13"]), ("coach", ["C13", "C8", "C10"])] {
            XCTAssertTrue(choix(.fin, ton: t, derniere: true).isDisjoint(with: non), t)
            XCTAssertTrue(choix(.fin, ton: t).isSuperset(of: non), t)
        }
        // Déjà dites : pas deux fois tant qu'il en reste ; toutes dites, elles reviennent
        XCTAssertEqual(choix(.debut, dites: cles("G", 1...5)), ["G6"])
        XCTAssertEqual(choix(.debut, dites: cles("G", 1...6)), cles("G", 1...6))
        // Trop longue pour le temps qui reste : une plus courte, sinon le silence, même si une phrase déjà dite tiendrait
        XCTAssertEqual(choix(.debut, reste: 3, durees: ["G4": 1.2]), ["G4"])
        XCTAssertEqual(choix(.debut, reste: 3), [])
        XCTAssertEqual(choix(.debut, reste: 3, dites: ["G4"], durees: ["G4": 1.2]), [])
        XCTAssertNil(VoixCoach.choisir(.debut, ton: "gentil", reste: 60, dites: [], duree: { _ in nil }), "fichiers absents")
        // Un repos de 15 s suffit à toutes, dans chaque voix et chaque langue
        for v in [Voix.chloe, .james] { for l in ["fr", "en"] { for t in ["gentil", "taquin", "coach"] { for c in VoixCoach.cles(.repos, ton: t, derniere: false) {
            XCTAssertLessThanOrEqual((VoixCoach.duree(c, v, l) ?? 99) + VoixCoach.calme, 9, c)
        } } } }
    }

    // MARK: Pendant une étape

    private func phrases() -> [String] { dit.flatMap { $0 }.filter { "GTC".contains($0.first!) && $0.count <= 3 } }
    private func finirSerie() { if !e.autoWork { e.startAuto() }; e.advance(seule: true) }

    /// 3/7 automatique : une phrase au début, le compte, une phrase au 3e repos, une à la fin
    func testUneEtapeEntiere() throws {
        u.set(true, forKey: "auto37")
        e.start(day: "lun", week: "A", block: 1, warm: false)
        XCTAssertNotNil(e.leadIn)
        XCTAssertEqual(phrases().count, 1, "début : \(dit)")
        XCTAssertTrue(VoixCoach.cles(.debut, ton: "taquin", derniere: false).contains(phrases()[0]))
        XCTAssertLessThanOrEqual(VoixCoach.duree(phrases()[0]) ?? 9, 2, "courte : le compte la suit")
        dit = []
        for n in 1...3 {
            while e.step?.work != true { e.skipRest() }
            finirSerie()
            XCTAssertEqual(phrases().count, n == 3 ? 1 : 0, "repos \(n) : \(dit)")
        }
        XCTAssertEqual(dit.filter { ["3", "4", "5"].contains($0.last!) }, [["3"], ["4"], ["5"]], "le compte part avec la série")
        dit = []
        for _ in 4...20 {
            while e.step?.work != true { e.skipRest() }
            finirSerie()
        }
        XCTAssertFalse(e.active)
        XCTAssertEqual(phrases().count, 1 + 5, "repos 6, 9, 12, 15 et 18, puis la fin")
        XCTAssertEqual(Set(phrases()).count, 6, "jamais deux fois la même")
        XCTAssertTrue(VoixCoach.cles(.fin, ton: "taquin", derniere: false).contains(phrases().last!))
    }

    func testRienApresUnArretNiUneSerieSautee() {
        u.set(false, forKey: "auto37")
        e.start(day: "lun", week: "A", block: 1, warm: false)
        dit = []
        for _ in 0..<12 { e.advance(timed: false) }
        XCTAssertEqual(phrases(), [], "séries sautées")
        e.advance()
        if e.isRest { e.skipRest() }
        e.stopStep()
        XCTAssertFalse(e.active)
        XCTAssertEqual(phrases(), [], "« Je n'y arrive plus »")
    }

    /// Un côté à la fois : le côté se dit avant la série, au changement, puis pendant le repos, jamais deux fois ; « Repos » après les deux
    func testLesDeuxCotes() throws {
        u.set(true, forKey: "auto37")
        u.set(false, forKey: "voixEncouragements")
        e.start(day: "mar", week: "A", block: 2, warm: false)
        XCTAssertEqual(dit, [["jambe-g"]])
        e.leadIn = nil; e.leadFini = true
        finirSerie()
        XCTAssertEqual(dit.suffix(2), [["3"], ["jambe-d"]])
        e.leadIn = nil
        finirSerie()
        XCTAssertTrue(e.isRest)
        XCTAssertEqual(dit.suffix(2), [["3"], ["repos"]])
        dit = []
        e.coteAuRepos(12)
        XCTAssertEqual(dit, [], "trop tôt")
        let d = try XCTUnwrap(VoixCoach.duree("jambe-g"))
        e.coteAuRepos(5 + d + 1.4)
        e.coteAuRepos(5 + d + 1.3)
        XCTAssertEqual(dit, [["jambe-g"]], "une fois, fini avant le décompte")
        e.skipRest()
        e.startAuto()
        XCTAssertEqual(dit.last, ["4"], "pas répété")
        // Repos passé avant : le côté part avec le compte
        e.advance(seule: true); e.leadIn = nil
        finirSerie()
        e.skipRest()
        XCTAssertEqual(dit.last, ["jambe-g", "5"])
    }

    func testSansVoixOuSonCoupe() {
        u.set(true, forKey: "auto37")
        for (cle, v) in [("voixCoach", "aucune" as Any), ("sound", false)] {
            u.set(v, forKey: cle)
            e.start(day: "lun", week: "A", block: 1, warm: false)
            for _ in 0..<3 { finirSerie(); e.skipRest() }
            XCTAssertEqual(dit, [], cle)
            e.quit()
            u.removeObject(forKey: cle)
        }
        // Encouragements coupés : le compte seul
        u.set(false, forKey: "voixEncouragements")
        e.start(day: "lun", week: "A", block: 1, warm: false)
        for _ in 0..<4 { finirSerie(); e.skipRest() }
        XCTAssertEqual(phrases(), [])
        XCTAssertTrue(dit.contains(["3"]))
    }

    /// Phrase déjà dite pendant « Étape suivante » : pas une deuxième au départ ; après l'échauffement, la série automatique part sans phrase
    func testUneSeulePhraseDeDebut() {
        u.set(true, forKey: "auto37")
        VoixCoach.commencer(day: "lun", week: "A")
        VoixCoach.debutDit = VoixCoach.etape("lun", "A", 1)
        e.start(day: "lun", week: "A", block: 1, warm: false)
        XCTAssertEqual(phrases(), [])
        e.quit()
        e.start(day: "lun", week: "A", block: 1, warm: true)
        XCTAssertTrue(e.inWarmup)
        e.advance()
        XCTAssertTrue(e.autoWork)
        XCTAssertEqual(phrases(), [])
    }

    /// Écouter une voix (réglage, guide) : même son coupé, et rien n'est retenu
    func testEssayerUneVoix() {
        u.set(false, forKey: "sound")
        VoixCoach.essayer(.james, ton: "gentil")
        XCTAssertEqual(dit.count, 1)
        XCTAssertTrue(dit[0][0].hasPrefix("G"))
        XCTAssertNil(u.object(forKey: "voixCoach"))
        XCTAssertNil(u.object(forKey: "relTone"))
    }

    func testReglagesSauvegardes() {
        XCTAssertTrue(Set(Reglages.cles).isSuperset(of: ["voixCoach", "voixEncouragements", "relTone", "auto37"]))
    }
}

/// La page « Voix du coach » (même classe que les autres images : une par langue)
extension ImagesTests {
    func testVoixDuCoach() throws {
        let u = UserDefaults.standard
        addTeardownBlock { @MainActor in SoundKit.shared.ecoute = nil }
        Tempo.auto = true
        var dit: [[String]] = []
        SoundKit.shared.ecoute = { dit.append($0) }
        var x = try fige(NavigationStack { VoixPage() })
        verifier(x, "reglage-voix")
        x.toucher("voix-ecouter-james")
        XCTAssertEqual(dit.count, 1)
        XCTAssertEqual(Voix.choisie, .chloe, "écouter ne choisit pas")
        x.toucher("voix-james")
        XCTAssertEqual(Voix.choisie, .james)
        XCTAssertNil(x.alerte, "« Auto » est déjà allumé")
        x.toucher("voix-encouragements")
        XCTAssertFalse(Voix.encourage)
        x.toucher("voix-compte")
        x.jusqua("le même réglage que « Auto »") { !Tempo.auto }
        // Choisir une voix propose le compte
        x.toucher("voix-chloe")
        x.choisir(L("Pas maintenant"))
        XCTAssertFalse(Tempo.auto)
        x.fermer()
        x = try fige(NavigationStack { VoixPage() })
        x.toucher("voix-james")
        x.choisir(L("Allumer"))
        x.jusqua("« Auto » s'allume") { Tempo.auto }
        x.toucher("voix-aucune")
        XCTAssertEqual(Voix.choisie, .aucune)
        XCTAssertFalse(Voix.encourage)
        x.fermer()
        // Depuis « Pendant la séance », son coupé
        let son = u.object(forKey: "sound")
        addTeardownBlock { u.set(son, forKey: "sound") }
        u.set(false, forKey: "sound")
        x = try fige(NavigationStack { SessionSettingsView() })
        x.toucher("reglages-voix")
        x.toucher("voix-son")
        x.jusqua("le son revient") { Prefs.sound }
    }
}
