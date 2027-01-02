import SwiftUI
import XCTest
@testable import Muscu37

/// Essai guidé : ses écrans, l'ordre de ses pages, et surtout rien d'enregistré
extension ImagesTests {
    private var ud: UserDefaults { .standard }
    /// Les pages s'enchaînent comme dans l'appli
    private struct Hote: View { var body: some View { ZStack { if let p = Essai.shared.phase { EssaiView(phase: p) {} } } } }

    private func essai(_ p: Essai.Phase) -> EssaiView { EssaiView(phase: p) {} }
    private func fermerALaFin() { addTeardownBlock { @MainActor in Essai.shared.fermer() } }
    /// Choix des maquettes : plein écran, Chloé, gentil ; une séance il y a 5 jours
    private func commeLaMaquette() {
        ud.set(true, forKey: "accueilPleinEcran"); ud.set("gentil", forKey: "relTone")
        var l = seances(Date(), avant: [5])[0]
        l.day = "sam"
        s.data.logs = [l]
    }

    func testEcransDeLEssai() throws {
        commeLaMaquette()
        for (p, nom) in [(Essai.Phase.proposition, "essai-proposition"), (.serie, "essai-force"), (.repos, "essai-repos"), (.voix, "essai-voix"), (.trois, "essai-serie"), (.tempo, "essai-tempo"),
                         (.ressenti, "essai-ressenti"), (.suivante, "essai-suivante"), (.fin, "essai-fin"), (.bilan, "essai-bilan")] {
            let x = try fige(essai(p))
            verifier(x, nom)
            x.fermer()
        }
        // En pause : le rond rouge au centre, comme dans le coach
        for (p, nom) in [(Essai.Phase.repos, "essai-repos-pause"), (.trois, "essai-serie-pause")] {
            let x = try fige(essai(p))
            x.toucher("essai-pause")
            verifier(x, nom)
            x.fermer()
        }
    }

    func testEssaiSurUnPetitIPhone() throws {
        commeLaMaquette()
        for (p, nom) in [(Essai.Phase.voix, "essai-voix-petit"), (.trois, "essai-serie-petit"), (.tempo, "essai-tempo-petit"), (.nouveaute, "essai-nouveaute-petit")] {
            let x = try fige(essai(p).frame(width: 375), hauteur: 667)
            verifier(x, nom)
            x.fermer()
        }
    }

    /// Les deux vues, en vrai et en petit : en choisir une ne change l'appli qu'au bouton
    func testVueChoisieDansLEssai() throws {
        commeLaMaquette()
        fermerALaFin()
        Essai.shared.jouer(.vue)
        let x = try fige(Hote())
        x.attendre(1)
        verifier(x, "essai-vue", masques: [CGRect(x: 26, y: 227, width: 118, height: 13), CGRect(x: 211, y: 227, width: 118, height: 13)])
        x.toucher("essai-liste")
        XCTAssertTrue(ud.bool(forKey: "accueilPleinEcran"), "pas encore gardée")
        x.toucher("essai-garder-vue")
        XCTAssertFalse(ud.bool(forKey: "accueilPleinEcran"), "la liste est gardée")
        XCTAssertEqual(Essai.shared.phase, .bilan)
    }

    func testFenetreDeLaVoix() throws {
        commeLaMaquette()
        ud.set(false, forKey: "accueilPleinEcran")
        fermerALaFin()
        let x = try fige(ZStack { TodayView(); essai(.nouveaute) })
        verifier(x, "essai-nouveaute", masques: [CGRect(x: 14, y: 60, width: 296, height: 30)])
        x.toucher("essai-voix")
        XCTAssertEqual(Essai.shared.phase, .voix)
        Essai.shared.fermer()
    }

    /// Profil › Aide › Essai guidé : tout l'essai, ou une partie
    func testPartiesDansLAide() throws {
        fermerALaFin()
        let ui = UIState()
        ui.showProfile = true
        let x = try fige(NavigationStack { AideView() }, ui: ui)
        x.toucher("aide-essai")
        x.jusqua("la page s'ouvre") { x.element("essai-tout") != nil }
        x.attendre(0.6)
        verifier(x, "essai-parties")
        for (id, phase) in [("essai-partie-vue", Essai.Phase.vue), ("essai-partie-force", .serie), ("essai-partie-voix", .voix), ("essai-partie-cycle", .trois), ("essai-partie-fin", .ressenti), ("essai-tout", .proposition)] {
            ui.showProfile = true
            x.toucher(id)
            XCTAssertFalse(ui.showProfile, "le Profil se ferme")
            x.jusqua(id) { Essai.shared.phase == phase }
            Essai.shared.fermer()
        }
    }

    /// Chaque bouton de l'essai, du début à la fin : rien n'est écrit, sauf la vue, la voix et le ton
    func testToutLEssaiNEcritRien() throws {
        fermerALaFin()
        func donnees() throws -> Data { let c = JSONEncoder(); c.outputFormatting = .sortedKeys; return try c.encode(s.data) }
        let avant = try donnees(), tempo = Tempo.echantillons()
        Essai.shared.lancer()
        let x = try fige(Hote())
        func page(_ p: Essai.Phase?, _ boutons: String..., line: UInt = #line) {
            x.jusqua("page \(String(describing: p))", { Essai.shared.phase == p }, line: line)
            x.attendre(0.4)
            for b in boutons { x.toucher(b, line: line) }
        }
        page(.proposition, "essai-commencer")
        page(.vue, "essai-liste", "essai-plein", "essai-garder-vue")
        page(.serie, "essai-charge-moins", "essai-charge-plus", "essai-charge-plus")
        XCTAssertEqual(x.element("essai-charge")?.accessibilityLabel, "22 kg")
        page(.serie, "essai-fait")
        page(.repos, "essai-pause", "essai-passer-repos")
        page(.derniere)
        XCTAssertNotNil(x.element("essai-serie-2"))
        page(.derniere, "essai-fait")
        page(.voix, "essai-voix-james", "essai-ton-2")
        XCTAssertNil(ud.string(forKey: "voixCoach"), "pas encore gardée")
        page(.voix, "essai-garder-voix")
        x.choisir(L("Pas maintenant"))
        XCTAssertEqual(Voix.choisie, .james)
        XCTAssertEqual(Relances.tone, "coach")
        XCTAssertFalse(Tempo.auto, "allumé seulement si on dit oui")
        page(.trois, "essai-pause", "essai-serie-finie")
        page(.tempo)
        let lent = { x.element("essai-lent")?.accessibilityValue ?? "" }, depart = lent()
        x.toucher("essai-lent")
        XCTAssertNotEqual(lent(), depart, "la prochaine série change")
        page(.tempo, "essai-vite", "essai-plus-15", "essai-passer-repos")
        page(.quatre, "essai-serie-finie")
        page(.ressenti, "essai-corriger")
        x.jusqua("le résultat se corrige") { x.element("essai-corriger") == nil && x.contient(L("En partie")) }
        page(.ressenti, "essai-sans-repondre")
        page(.suivante, "essai-charge-plus", "essai-charge-moins", "essai-j-y-suis")
        page(.fin, "fin-seance-continuer")
        page(.bilan, "essai-explorer")
        page(nil)
        XCTAssertTrue(ud.bool(forKey: "accueilPleinEcran"), "la vue est gardée")
        XCTAssertEqual(try donnees(), avant, "ni séance, ni charge, ni XP")
        XCTAssertEqual(Tempo.echantillons(), tempo, "le tempo réglé dans l'essai est oublié")
        XCTAssertFalse(e.active)
        XCTAssertEqual(EssaiView.bilan.gain, 40)
    }

    /// Passer, à tout moment : rien n'est gardé. Une touche de ressenti suffit
    func testPasserEtRessenti() throws {
        fermerALaFin()
        let x = try fige(Hote())
        Essai.shared.jouer(.voix)
        x.toucher("essai-voix-aucune")
        x.toucher("essai-passer")
        XCTAssertNil(Essai.shared.phase)
        XCTAssertEqual(Voix.choisie, .chloe)
        Essai.shared.jouer(.fin)
        x.toucher("ressenti-essai-1")
        x.jusqua("la suite vient toute seule") { Essai.shared.phase == .suivante }
    }

    // MARK: Ordre et ouverture

    func testOrdreDesPages() {
        let essai = Essai.shared
        fermerALaFin()
        func suite() -> [Essai.Phase] {
            var p: [Essai.Phase] = []
            while let x = essai.phase, p.count < 30 { p.append(x); essai.suite(x) }
            return p
        }
        essai.lancer()
        XCTAssertEqual(suite(), [.proposition, .vue, .serie, .repos, .derniere, .voix, .trois, .tempo, .quatre, .ressenti, .suivante, .fin, .bilan])
        essai.jouer(.force)
        XCTAssertEqual(suite(), [.serie, .repos, .derniere, .bilan])
        essai.jouer(.voix, .cycle)
        XCTAssertEqual(suite(), [.voix, .trois, .tempo, .quatre, .bilan])
        // Deux touchers rapides : une seule page passée
        essai.jouer(.force)
        essai.suite(.serie)
        essai.suite(.serie)
        XCTAssertEqual(essai.phase, .repos)
    }

    /// Nouvelle installation : tout l'essai, jamais la fenêtre de la voix. Mise à jour : la fenêtre, une seule fois
    func testPropositionDeLEssai() {
        let essai = Essai.shared, cles = ["essaiPropose", "voixProposee"], avant = cles.map { ud.object(forKey: $0) }
        essai.actif = true
        cles.forEach { ud.removeObject(forKey: $0) }
        addTeardownBlock { @MainActor in
            essai.actif = false; essai.fermer()
            for (k, v) in zip(cles, avant) { if let v { UserDefaults.standard.set(v, forKey: k) } else { UserDefaults.standard.removeObject(forKey: k) } }
        }
        essai.proposer(si: false)
        XCTAssertNil(essai.phase, "quelque chose est en cours : ce sera plus tard")
        essai.proposer(si: true)
        XCTAssertEqual(essai.phase, .proposition)
        essai.fermer()
        essai.proposer(si: true)
        XCTAssertNil(essai.phase, "une seule fois, et pas la voix : l'essai la montrait")
        // Installée avant la 2.21, l'essai déjà proposé
        ud.removeObject(forKey: "voixProposee")
        essai.proposer(si: false)
        XCTAssertNil(essai.phase)
        essai.proposer(si: true)
        XCTAssertEqual(essai.phase, .nouveaute)
        essai.fermer()
        essai.proposer(si: true)
        XCTAssertNil(essai.phase, "une seule fois")
    }

    // MARK: Minuteurs

    /// La voix compte en descendant, la pause l'arrête, la fin passe au repos toute seule
    func testLaVoixCompteLaSerieDeLEssai() throws {
        var dit: [String] = [], fini: [Bool] = []
        SoundKit.shared.ecoute = { dit += $0 }
        addTeardownBlock { @MainActor in SoundKit.shared.ecoute = nil }
        let x = try ecran(SerieEssai(n: 3, tempo: [SerieEssai.ex: [1.5]], voix: .chloe) { fini.append($0) })
        x.jusqua("« 3 »") { dit == ["3"] }
        x.toucher("essai-pause")
        x.attendre(2)
        XCTAssertEqual(dit, ["3"], "en pause, elle se tait")
        x.toucher("essai-pause")
        x.jusqua("la série finit seule") { fini == [true] }
        XCTAssertEqual(dit, ["3", "2", "derniere"])
    }

    func testLeReposDeLEssaiFinitSeul() throws {
        var fini: [Bool] = []
        let x = try ecran(ReposEssai(duree: 3, ensuite: Text(verbatim: "a"), titre: "b", texte: "c") { fini.append($0) })
        x.toucher("essai-pause")
        x.attendre(3.5)
        XCTAssertEqual(fini, [], "en pause, il attend")
        x.toucher("essai-pause")
        x.jusqua("il finit seul") { fini == [true] }
    }
}
