import SwiftUI
import XCTest
@testable import Muscu37

/// Progrès et séance passée : écrans de la 2.20 comparés à leur image, et ce que leurs boutons changent
extension ImagesTests {
    /// Une vraie séance du mardi 8 décembre : toutes les séries, une arrêtée en route, une non faite, un vélo coché trop vite
    func seancePassee() -> LogItem {
        let blocs = P.day("lun").blocks("A"), base = jeudi.addingTimeInterval(-2 * 86_400)
        var l = LogItem(id: D.string(base) + "-lun", date: D.string(base), day: "lun", week: "A", entries: blocs.enumerated().flatMap { i, b in
            b.ex.map { Entry(ex: $0, fmt: P.fmt(b, upper: P.day("lun").upper, week: "A"), kg: P.cardioEx.contains($0) ? 0 : 20 + Double(i) * 5, ok: true, step: i, res: "ok", feel: 1 + i % 3) }
        })
        if let k = l.entries.firstIndex(where: { $0.fmt == "37" }) { l.entries[k].res = "part"; l.entries[k].ok = false; l.entries[k].last = [7, 6] }
        if let k = l.entries.firstIndex(where: { $0.step == 2 }) { l.entries[k].res = "skip"; l.entries[k].ok = false; l.entries[k].feel = nil }
        for k in l.entries.indices where P.cardioEx.contains(l.entries[k].ex) { l.entries[k].fast = true; l.entries[k].feel = nil }
        l.start = base; l.end = base.addingTimeInterval(4320)
        return l
    }

    /// Cinq semaines de séances avant le jeudi 10 décembre 2026, et des pesées inventées
    private func historique() {
        s.maintenant = { [jeudi] in jeudi }
        s.data.logs = seances(jeudi, avant: [30, 27, 24, 21, 17, 14, 10, 7, 4]).map { l in
            var l = l
            let debut = D.date(l.date).addingTimeInterval(18 * 3600)
            l.start = debut; l.end = debut.addingTimeInterval(4860)
            l.entries = l.entries.map { var e = $0; e.feel = 1; return e }
            return l
        } + [seancePassee()]
        s.data.weights = [(31, 81.0), (24, 80.9), (17, 80.7), (10, 80.5), (4, 80.6), (2, 80.5), (0, 80.2)].map { n, kg in
            let j = D.string(jeudi.addingTimeInterval(Double(-n) * 86_400))
            return Weigh(id: j, date: j, kg: kg, source: n == 0 ? "sante" : nil)
        }
    }
    private func page(_ v: some View, _ nom: String, hauteur: CGFloat = 852) throws -> Ecran {
        let x = try fige(NavigationStack { v }, hauteur: hauteur)
        verifier(x, nom)
        return x
    }
    private func calendrier(_ vue: Int, _ jour: Date) throws -> Ecran {
        try fige(CalendarCard(view: .constant(vue), anchor: .constant(jour)).padding(20).frame(maxHeight: .infinity, alignment: .top).background(T.bg), hauteur: 480)
    }

    func testProgresEtCalendrier() throws {
        historique()
        let x = try fige(ProgressScreen())
        verifier(x, "progres")
        for id in ["charges", "series", "cardio", "poids", "repas", "seances"] { XCTAssertNotNil(x.element("progres-" + id), id) }
        let mardi = D.date(seancePassee().date)
        let j = try calendrier(0, mardi)
        verifier(j, "calendrier-jour")
        j.toucher("modifier-seance")
        j.jusqua("la séance s'ouvre") { j.element("enregistrer-seance") != nil }
        let semaine = try calendrier(1, mardi)
        verifier(semaine, "calendrier-semaine")
        semaine.toucher("semaine-" + D.string(mardi))
        semaine.jusqua("toucher une séance l'ouvre") { semaine.element("enregistrer-seance") != nil }
        verifier(try calendrier(3, mardi), "calendrier-annee")
        var choisi: Date?, aujourdhui = false
        let m = try fige(MonthScroller(anchor: jeudi, aujourdhui: { aujourdhui = true }) { choisi = $0 })
        verifier(m, "tous-les-mois")
        m.toucher("tous-" + D.string(mardi))
        XCTAssertEqual(choisi.map(D.string), D.string(mardi))
        m.toucher("mois-aujourdhui")
        XCTAssertTrue(aujourdhui)
    }

    /// Deux séances le même jour : les deux, dans le calendrier et dans « Toutes les séances »
    func testDeuxSeancesLeMemeJour() throws {
        historique()
        var l = seancePassee()
        l.id += "-2"; l.day = "mar"
        s.data.logs.append(l)
        let x = try calendrier(0, D.date(l.date))
        for d in ["lun", "mar"] { XCTAssertTrue(x.contient(P.day(d).titleL), d) }
        XCTAssertNil(x.element("modifier-seance"), "chaque ligne ouvre la sienne")
        let t = try page(SeancesPage(), "toutes-seances")
        for id in [l.id, seancePassee().id] { XCTAssertNotNil(t.element("toutes-" + id), id) }
        t.toucher("toutes-" + l.id)
        t.jusqua("toucher ouvre la séance") { t.element("enregistrer-seance") != nil }
    }

    func testPagesDeProgres() throws {
        historique()
        _ = try page(ChargesPage(exKey: .constant(s.exerciseKeys.first { $0.hasSuffix("|cl") } ?? ""), mesure: .constant("kcal")), "progres-charges")
        let v = try page(VolumePage(), "progres-series")
        XCTAssertFalse(v.contient(Anatomy.portions["pec_haut"]!), "groupes fermés")
        v.toucher("volume-pectoraux")
        v.jusqua("les muscles du groupe") { v.contient(Anatomy.portions["pec_haut"]!) }
        v.attendre(0.6)
        verifier(v, "progres-series-ouvert")
        v.toucher("volume-pectoraux")
        v.jusqua("refermé") { !v.contient(Anatomy.portions["pec_haut"]!) }
        v.toucher("volume-semaine-1")
        v.jusqua("semaine B") { v.contient(String(localized: "Semaine \("B")")) }
        XCTAssertEqual(Volume.groupes.flatMap(\.muscles).sorted(), Anatomy.order.sorted(), "chaque muscle dans un seul groupe")
        let p = try page(PoidsPage(), "progres-poids")
        XCTAssertNotNil(p.element("pesee-date"))
        p.toucher("pesee-date")
        _ = try page(RepasPage(jour: jeudi, repas: Sante.Nutrition(kcal: 1840, protein: 118, carbs: 190, fat: 61)), "progres-repas", hauteur: 480)
        s.data.logs = []
        _ = try page(ChargesPage(exKey: .constant(""), mesure: .constant("kcal")), "progres-charges-vide", hauteur: 320)
    }

    /// Vélo coché trop vite : la page dit pourquoi, et les minutes notées dans la séance le font compter, sans XP de plus
    func testVeloNonCompte() throws {
        historique()
        var l = seancePassee()
        s.data.logs = [l]
        s.save()
        l = try XCTUnwrap(s.log(l.id))
        let velo = try XCTUnwrap(VeloSemaine.liste(s.data.logs, now: jeudi).first)
        XCTAssertEqual(velo.minutes, 0)
        let avant = s.progression.xp, x = try page(CardioPage(sante: CardioSante()), "progres-cardio")
        XCTAssertTrue(x.contient(L("Non compté")))
        x.toucher("velo-minutes")
        x.jusqua("le vélo s'ouvre dans la séance") { x.element("minutes") != nil }
        l.entries[velo.index].mins = 20
        s.updateLog(l)
        XCTAssertEqual(VeloSemaine.liste(s.data.logs, now: jeudi).first?.minutes, 20)
        XCTAssertEqual(Series.cardioApp(s.data.logs, now: jeudi).tranquille + Series.cardioApp(s.data.logs, now: jeudi).fractionne, 20)
        XCTAssertEqual(s.progression.xp, avant)
    }

    /// Dernière série corrigée : ni XP, ni charge conseillée, ni flamme ne changent ; rien n'est écrit avant « Enregistrer »
    func testCorrigerUnExercice() throws {
        historique()
        s.save()
        var l = try XCTUnwrap(s.log(seancePassee().id))
        let k = try XCTUnwrap(l.entries.firstIndex { $0.fmt == "37" && $0.result == "part" }), e = l.entries[k]
        var recu: Entry?
        let x = try fige(EntryEditor(entry: e, series: 4, minutes: 20, nouveau: false) { recu = $0 } retirer: {})
        verifier(x, "corriger")
        x.toucher(L("Diminuer") + ", " + String(localized: "Dernière série, cycle \(2)"))
        XCTAssertNil(recu)
        x.toucher("enregistrer-exercice")
        XCTAssertEqual(recu?.last, [7, 5])
        let avant = (s.progression.xp, s.serie.jours, Store.advise(ex: e.ex, fmt: e.fmt, history: s.history(e.ex, e.fmt)))
        l.entries[k] = try XCTUnwrap(recu)
        s.updateLog(l)
        XCTAssertEqual(s.log(l.id)?.entries[k].last, [7, 5])
        XCTAssertEqual(s.progression.xp, avant.0)
        XCTAssertEqual(s.serie.jours, avant.1)
        XCTAssertEqual(Store.advise(ex: e.ex, fmt: e.fmt, history: s.history(e.ex, e.fmt)), avant.2)
    }

    /// Petit iPhone et grands textes : rien de coupé
    func testPetitEcranGrandsTextes() throws {
        historique()
        let l = seancePassee(), e = try XCTUnwrap(l.entries.first { $0.result == "part" })
        func petit(_ v: some View) -> some View { v.environment(\.dynamicTypeSize, .xxxLarge).frame(width: 320) }
        verifier(try fige(petit(ProgressScreen())), "progres-petit")
        verifier(try fige(petit(NavigationStack { PoidsPage() })), "progres-poids-petit")
        verifier(try fige(petit(EntryEditor(entry: e, series: 4, minutes: 20, nouveau: false) { _ in } retirer: {})), "corriger-petit")
    }

    /// Jour prévu : « Démarrer » passe sur Aujourd'hui et lance le coach
    func testDemarrerUneSeancePrevue() throws {
        let jour = try XCTUnwrap((0..<8).map { Date().addingTimeInterval(Double($0) * 86_400) }.first { s.plannedDay(on: D.string($0)) != nil })
        let ui = UIState()
        ui.tab = 2
        let x = try ecran(CalendarCard(view: .constant(0), anchor: .constant(jour)), ui: ui)
        x.toucher("demarrer-prevue")
        XCTAssertEqual(ui.tab, 0)
        XCTAssertTrue(e.active)
        XCTAssertEqual(e.dayId, s.plannedDay(on: D.string(jour))?.id)
    }
}
