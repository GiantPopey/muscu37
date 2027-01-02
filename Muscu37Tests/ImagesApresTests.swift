import SwiftUI
import XCTest
@testable import Muscu37

/// Après la séance, Rangs et flamme : écrans de la 2.20 comparés à leur image
extension ImagesTests {
    /// Séances de `seances`, à la date d'essai (jeudi 10 décembre 2026)
    private func depart(_ avant: [Int]) {
        s.maintenant = { [jeudi] in jeudi }
        // `seances` commence la veille : un jour de plus pour pouvoir compter aujourd'hui
        s.data.logs = seances(jeudi.addingTimeInterval(86_400), avant: avant.map { $0 + 1 })
        s.data.defis = [:]
    }

    /// Résumé : 2 étapes sur 6 ne donnent pas de flamme ; étape trop rapide, étape pas faite, temps gardés
    func testResumeDeSeance() throws {
        s.maintenant = { [jeudi] in jeudi }
        let blocs = P.day("lun").blocks("A")
        var l = LogItem(id: "resume", date: D.string(jeudi), day: "lun", week: "A", entries: blocs.enumerated().flatMap { i, b in
            b.ex.map { Entry(ex: $0, fmt: P.fmt(b, upper: true, week: "A"), kg: 20, ok: i < 2, step: i, res: i < 2 ? "ok" : i == 2 ? "part" : "skip") }
        })
        l.start = jeudi; l.end = jeudi.addingTimeInterval(1860); l.warm = 300
        l.timing = (0..<2).map { BlockTiming(step: $0, total: 700, work: [40, 42], rest: [120]) }
        for i in l.entries.indices where l.entries[i].step == 2 { l.entries[i].fast = true; l.entries[i].res = "ok" }
        s.data.logs = [l]
        var x = try fige(SessionSummarySheet(log: l), hauteur: 1400)
        verifier(x, "resume")
        XCTAssertNotNil(x.element("flamme-ne-compte-pas"))
        for t in ["Trop rapide", "Non fait", "Échauffement"] { XCTAssertTrue(x.contient(L(t)), t) }
        x.fermer()
        // Trop rapide cochée « Fait » : rond jaune quand même ; la phrase compte comme la flamme, sans le vélo au début
        let e = Series.etapes(l, cardioCompte: false)
        XCTAssertFalse(Series.valide(l, cardioCompte: false))
        XCTAssertEqual([e.faites, e.sur, e.cardio], [2, blocs.count - 1, 1])
        XCTAssertEqual(Series.etapes(l).sur, blocs.count)
        l.entries = l.entries.map { var e = $0; e.fast = nil; e.res = "ok"; return e }
        s.data.logs = [l]
        x = try fige(SessionSummarySheet(log: l))
        XCTAssertNil(x.element("flamme-ne-compte-pas"))
        XCTAssertNotNil(x.element("seance-enregistree"))
    }

    /// Singulier et pluriel, dans les deux langues (la classe est relancée en français)
    func testPhraseSansFlamme() {
        let fr = Bundle.main.preferredLocalizations.first == "fr"
        XCTAssertEqual(FlammeNote.raison((2, 6, 0)), fr ? "2 étapes sur 6, il en faut 3" : "2 of 6 steps done, at least 3 needed")
        XCTAssertEqual(FlammeNote.raison((1, 5, 0)), fr ? "1 étape sur 5, il en faut 3" : "1 of 5 steps done, at least 3 needed")
        XCTAssertEqual(FlammeNote.raison((0, 1, 0)), fr ? "0 étape sur 1, il en faut 1" : "0 of 1 step done, at least 1 needed")
        XCTAssertEqual(FlammeNote.raison((2, 5, 1)), fr ? "2 étapes sur 5 hors vélo, il en faut 3" : "2 of 5 steps besides cycling, 3 needed")
        XCTAssertEqual(FlammeNote.raison((0, 0, 1)), L("Le vélo seul compte à partir du rang Régulier"))
        XCTAssertEqual(etapesSur(1, 1), fr ? "1 étape sur 1" : "1 of 1 step")
    }

    func testFlammeEnFete() throws {
        depart([2, 0])
        var ferme = false
        var x = try fige(SerieFeteView(fete: SerieFete(titre: L("Flamme allumée"), detail: L("2 séances sur 7 jours : garde ce rythme pour la faire grandir."))) { ferme = true })
        verifier(x, "flamme-fete")
        x.toucher("serie-continuer")
        XCTAssertTrue(ferme)
        x.fermer()
        depart(Array(stride(from: 21, through: 0, by: -3)))
        XCTAssertEqual(s.serie.palier, 1)
        x = try fige(SerieFeteView(fete: SerieFete(titre: L("Nouvelle couleur"), detail: String(localized: "\(s.serie.jours) jours : ta flamme change de couleur."))) {})
        verifier(x, "flamme-couleur")
    }

    /// Éteinte : le record est gardé ; décharge en cours : la flamme attend ; proposée : son bouton l'accepte
    func testFlammeEteinteEtDecharge() throws {
        depart([28, 26, 24, 22])
        XCTAssertEqual(s.serie.etat, .braise)
        var x = try fige(SerieSheet())
        verifier(x, "flamme-eteinte")
        x.toucher("serie-regles")
        x.jusqua("bonus et règles") { x.element("serie-bonus") != nil }
        x.fermer()
        depart(Array(stride(from: 28, through: 2, by: -2)))
        s.data.decharges = [Series.cle(jeudi)]
        XCTAssertTrue(s.serie.enDecharge)
        x = try fige(SerieSheet())
        verifier(x, "flamme-decharge")
        XCTAssertNil(x.element("serie-decharge"), "déjà acceptée")
        x.fermer()
        s.data.decharges = []
        depart([0])
        let modele = s.data.logs[0]
        s.data.logs = stride(from: 86, through: 0, by: -2).map { n in
            var l = modele
            l.date = D.string(Calendar.current.date(byAdding: .day, value: -n, to: jeudi)!)
            l.id = l.date + "-" + l.day
            return l
        }
        let lundi = try XCTUnwrap(s.serie.dechargeProposee, "\(s.serie.jours) jours")
        x = try fige(SerieSheet())
        x.toucher("serie-decharge")
        XCTAssertEqual(s.data.decharges, [lundi])
        x.jusqua("la proposition disparaît") { x.element("serie-decharge") == nil }
    }

    /// Séance d'hier encore ouverte : la flamme attend, le bouton y ramène, et aucun glaçon à acheter
    func testFlammeEnSursis() throws {
        let b = P.defaultDays[0].plan[0], f = P.fmt(b, upper: true, week: "A")
        s.data.logs = seances(Date(), avant: [7, 4])
        var d = Draft()
        d.started = Date(); d.touche = Date()
        for x in b.ex { d.res[x + "|" + f] = ExRes(state: "ok") }
        s.data.drafts[Store.today() + "lunA"] = d
        s.maintenant = { Date().addingTimeInterval(86_400) }
        XCTAssertTrue(s.serie.enSursis)
        let ui = UIState()
        ui.showSerie = true; ui.tab = 1
        let x = try ecran(SerieSheet(), ui: ui)
        x.jusqua("le bouton de la séance") { x.element("serie-reprendre") != nil }
        XCTAssertNil(x.element("serie-acheter-glacon"))
        x.toucher("serie-reprendre")
        XCTAssertEqual(ui.jour, "lun")
        XCTAssertEqual(ui.tab, 0)
        XCTAssertFalse(ui.showSerie)
    }

    func testRangs() throws {
        // Rang 2, comme la planche 74 ; puis un petit iPhone
        s.maintenant = { [jeudi] in jeudi }
        s.data.logs = seances(jeudi, avant: [8, 6, 4, 2])
        verifier(try fige(RanksView()), "rangs")
        verifier(try fige(RanksView().frame(width: 320), hauteur: 667), "rangs-petit")
    }

    /// Récompenses (planche 74) : ouvertes par le disque, même vides ; huit disques gagnés, celui de la semaine en rouge, le défi dessous
    func testMesDisques() throws {
        depart([])
        var x = try fige(RanksView())
        x.toucher("disques")
        x.jusqua("la collection s'ouvre, vide") { x.element("disques-semaine") != nil }
        XCTAssertTrue(x.contient(String(localized: "\(0) disques")))
        XCTAssertNotNil(x.element("defi"))
        x.toucher("recompenses-1")
        x.jusqua("les barres") { x.element("barre-acier") != nil }
        x.toucher("recompenses-0")
        x.jusqua("les disques") { x.element("disques-semaine") != nil }
        x.fermer()
        // Semaines 44 à 51 : lundi, mercredi, vendredi ; puis le lundi de la semaine 52
        let lundi = jeudi.addingTimeInterval(11 * 86_400), modele = s.data.logs.first ?? seances(jeudi, avant: [1])[0]
        s.maintenant = { lundi.addingTimeInterval(86_400) }
        var ns = [0]
        for k in 1...8 { ns += [-7 * k, 2 - 7 * k, 4 - 7 * k] }
        s.data.logs = ns.sorted().map { n in
            var l = modele
            l.date = D.string(lundi.addingTimeInterval(Double(n) * 86_400)); l.id = l.date + "-" + l.day; l.warm = 300
            return l
        }
        s.data.defis = ["2026-11-02": Defi(), "2026-11-23": Defi(), "2026-12-14": Defi(), "2026-12-21": Defi()]
        x = try fige(NavigationStack { RecompensesView() })
        verifier(x, "mes-disques")
    }

    /// Barres : la bonne est encadrée ; une barre débloquée s'équipe, une barre à gagner dit ce qui manque
    func testBarres() throws {
        depart([3, 1])
        s.data.skin = "acier"
        XCTAssertTrue(Skins.unlocked("bois", s.progression))
        let x = try fige(NavigationStack { RecompensesView(barres: true) }, hauteur: 1000)
        verifier(x, "barres")
        x.toucher("barre-bois")
        x.toucher("barre-equiper")
        XCTAssertEqual(s.data.skin, "bois")
        x.jusqua("équipée") { x.contient(L("Équipée : elle apparaît dans le coach.")) }
        x.fermer()
        verifier(try fige(SkinDetail(skin: Skins.get("or"))), "barre-detail")
    }

    /// Barre du bas : lisible au-dessus des boutons rouges qui défilent dessous, mini-barre du coach et « Annuler » posés sur elle
    func testBarreDuBas() throws {
        let x = try fige(NavigationStack { ScrollView { VStack { ForEach(0..<14, id: \.self) { i in Button("\(i)") {}.buttonStyle(PrimaryButton()) } }.padding(20) }.background(T.bg).pageHeader(title: "Rangs", onglet: 1) })
        verifier(x, "barre-bas")
        x.fermer()
        let y = try fige(RootView())
        y.attendre(1.5)   // l'écran de lancement s'efface
        y.toucher("onglet-rangs")
        y.jusqua("Rangs") { y.element("rang-1") != nil }
        y.toucher("onglet-progres")
        y.jusqua("Progrès") { y.element("progres-poids") != nil }
        y.toucher("onglet-aujourdhui")
        y.jusqua("Aujourd'hui") { y.element("demarrer") != nil }
        y.toucher("onglet-rangs")
        e.start(day: "lun", week: "A", block: 1, warm: false)
        e.minimized = true
        y.jusqua("mini-barre") { y.element("mini-coach") != nil }
        y.attendre(0.8)   // elle arrive en fondu
        verifier(y, "barre-bas-mini")
    }
}
