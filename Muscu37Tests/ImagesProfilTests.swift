import SwiftUI
import XCTest
@testable import Muscu37

/// Profil et réglages : pages de la 2.20 comparées à leur image, et chaque commande qu'aucun parcours ne touche
extension ImagesTests {
    private func page(_ v: some View, _ hauteur: CGFloat = 852) throws -> Ecran { try fige(NavigationStack { v }, hauteur: hauteur) }

    /// Un réglage de l'appli remis comme avant à la fin du test
    private func regler(_ cle: String, _ v: Any?) {
        let u = UserDefaults.standard, avant = u.object(forKey: cle)
        u.set(v, forKey: cle)
        addTeardownBlock { if let avant { u.set(avant, forKey: cle) } else { u.removeObject(forKey: cle) } }
    }

    /// Dossier de copies fictif : trois copies, celle du 29 décembre faite juste après « Bas 2 »
    private func copies() throws {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("Muscu37", isDirectory: true)
        try? FileManager.default.removeItem(at: d)
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        for n in ["2026-12-29-210300", "2026-12-27-112000", "2026-12-20-180500"] {
            try Data("{}".utf8).write(to: d.appendingPathComponent(Sauvegarde.prefix + n + ".json"))
        }
        XCTAssertTrue(Sauvegarde.remember(d))
        addTeardownBlock { Sauvegarde.forget(); try? FileManager.default.removeItem(at: d) }
        var l = LogItem(id: "2026-12-29-sam", date: "2026-12-29", day: "sam", week: "A", entries: [])
        l.end = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 21, minute: 2))
        s.data.logs = [l]
    }

    func testProfil() throws {
        s.data.logs = seances(jeudi, avant: [2, 4, 6])
        s.maintenant = { [jeudi] in jeudi }
        let x = try fige(ProfileView())
        // Premier affichage lent sur un Mac chargé
        x.jusqua("le profil s'affiche") { x.element("reglages-seances") != nil }
        for id in ["reglages-seances", "reglages-pendant", "reglages-rappels", "absences", "reglages-sante", "reglages-donnees", "reglages-apparence", "reglages-aide", "prenom", "photo-menu", "profil-niveau"] {
            XCTAssertNotNil(x.element(id), id)
        }
        verifier(x, "profil", masques: [CGRect(x: 0, y: 812, width: 393, height: 40)])   // numéro de version
        x.toucher("reglages-seances")
        x.jusqua("« Mes séances » ouvre l'éditeur") { x.element("ajouter-etape") != nil || x.contient(L("Programme")) }
        x.fermer()
        verifier(try fige(ProfileView().environment(\.dynamicTypeSize, .accessibility1), hauteur: 667), "profil-grand")
    }

    func testReglagesDeLaSeance() throws {
        Tempo.auto = true
        var x = try page(SessionSettingsView())
        x.toucher(L("Explication") + ", " + L("Séries automatiques"))
        x.jusqua("la bulle s'ouvre") { x.contient(L("La voix compte tes répétitions à ton tempo, puis le repos part tout seul.")) }
        verifier(x, "reglage-bulle")
        x.fermer()
        verifier(try page(SessionSettingsView().environment(\.dynamicTypeSize, .accessibility1), 667), "reglage-seance-grand")
        regler("idleMin", 5)
        x = try page(SessionSettingsView())
        x.toucher("toujours-la-moins")
        XCTAssertEqual(UserDefaults.standard.integer(forKey: "idleMin"), 4)
        x.fermer()
        regler("sndRepeats", 1)
        x = try page(SoundSettingsView())
        verifier(x, "reglage-son")
        x.toucher("son-repetitions-plus")
        XCTAssertEqual(UserDefaults.standard.integer(forKey: "sndRepeats"), 2)
        x.toucher("son-ecouter")
        x.fermer()
        let avant = Tempo.echantillons()
        addTeardownBlock { Tempo.remplacer(avant) }
        Tempo.remplacer(["poulPecs": [3.4], "curlBarre": [3.8], "legExt": [3.9]])
        verifier(try page(TempoExercicesView()), "tempo-exercices")
        Tempo.remplacer([:])
        XCTAssertTrue(try page(TempoExercicesView()).contient(L("Rien de mesuré")))
    }

    func testRappels() throws {
        let debut = Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        s.data.rappels = [Rappel(id: "a", kind: .seance, days: [1, 4, 6], hour: 17, minute: 30, start: debut),
                          Rappel(id: "b", kind: .pesee, days: [7], hour: 8, minute: 0, start: debut)]
        var x = try page(RappelsView(demander: { false }))
        x.jusqua("notifications coupées") { x.element("rappels-reglages") != nil }
        verifier(x, "rappels")
        x.toucher("ajouter-rappel")
        x.jusqua("l'éditeur s'ouvre") { x.element("enregistrer-rappel") != nil }
        XCTAssertNil(x.element("supprimer-rappel"), "un nouveau rappel ne se supprime pas")
        x.toucher("enregistrer-rappel")
        x.jusqua("rappel ajouté") { self.s.data.rappels.count == 3 }
        x.fermer()
        x = try fige(RappelEditor(rappel: s.data.rappels[0], nouveau: false))
        // Les prochaines dates changent chaque jour ; iOS n'écrit l'année du début que si elle est passée
        verifier(x, "rappel", masques: [CGRect(x: 0, y: 610, width: 393, height: 75), CGRect(x: 240, y: 487, width: 124, height: 37)])
        // Un changement : la croix demande avant de le perdre
        x.toucher(RappelPlanner.dayNames[1])
        x.toucher("fermer")
        x.choisir(L("Continuer"))
        x.toucher("enregistrer-rappel")
        XCTAssertEqual(s.data.rappels[0].days, [1, 2, 4, 6])
        x.toucher("supprimer-rappel")
        XCTAssertEqual(s.data.rappels.map(\.id).contains("a"), false)
    }

    func testResumeDUnRappel() {
        let debut = Date(timeIntervalSince1970: 1_700_000_000)
        func resume(_ j: [Int], _ n: Int = 1) -> String { RappelPlanner.summary(Rappel(kind: .seance, days: j, hour: 17, minute: 30, everyWeeks: n, start: debut)) }
        XCTAssertTrue(resume([1, 2, 3, 4, 5, 6, 7]).hasPrefix(L("Tous les jours")))
        XCTAssertTrue(resume([7]).contains(Calendar.current.weekdaySymbols[0]))
        XCTAssertTrue(resume([1, 7]).hasPrefix(Calendar.current.shortWeekdaySymbols[1] + ", " + Calendar.current.shortWeekdaySymbols[0]))
        XCTAssertTrue(resume([1], 2).hasSuffix(String(localized: "toutes les \(2) semaines")))
    }

    func testMotivationApparenceAide() throws {
        for (k, v) in [("relTone", "taquin"), ("relDays", 3), ("relOn", true), ("relName", true), ("rewSound", true), ("rewAnim", true), ("recapDimanche", true)] as [(String, Any)] { regler(k, v) }
        var x = try page(MotivationView())
        verifier(x, "motivation")
        x.toucher("recompense-ecouter")
        x.toucher("relance-jours-plus")
        XCTAssertEqual(Relances.firstAfter, 4)
        x.fermer()
        x = try page(ApparenceView())
        verifier(x, "apparence")
        x.toucher("reglages-barres")
        x.jusqua("les barres") { x.element("barre-acier") != nil }
        x.fermer()
        x = try page(AideView())
        verifier(x, "aide")
        x.toucher("aide-memo")
        x.jusqua("le mémo s'ouvre") { x.fenetre.rootViewController?.presentedViewController != nil }
        x.fermer()
    }

    /// En ce moment, prévue, passée ; une absence passée se supprime mais ses dates ne changent plus
    func testAbsences() throws {
        s.data.absences = [Absence(id: "p", start: "2026-11-02", end: "2026-11-09", kind: "blessure"), Absence(id: "c", start: "2026-12-01", end: "2031-01-05", kind: "vacances"),
                           Absence(id: "f", start: "2031-02-13", end: "2031-02-20", kind: "vacances")]
        verifier(try page(AbsencesView()), "absences")
        var x = try fige(AbsenceEditor(absence: Absence(id: "f", start: "2031-02-13", end: "2031-02-20", kind: "vacances"), nouvelle: false))
        XCTAssertTrue(x.contient(String(localized: "\(8) jours")))
        verifier(x, "absence")
        x.toucher("supprimer-absence")
        XCTAssertEqual(s.data.absences.map(\.id), ["p", "c"])
        x.fermer()
        x = try fige(AbsenceEditor(absence: s.data.absences[0], nouvelle: false))
        XCTAssertNil(x.element("enregistrer-absence"))
        x.toucher("supprimer-absence")
        XCTAssertEqual(s.data.absences.map(\.id), ["c"])
    }

    func testSante() throws {
        regler("sante", true)
        let x = try fige(NavigationStack { SantePage(refus: "détail d'iOS", lecture: { _ in (.permis, 12) }) }.environment(\.scenePhase, .active))
        x.jusqua("calories à compléter") { x.element("calories-completer") != nil }
        XCTAssertNotNil(x.element("sante-reglages"))
        XCTAssertNotNil(x.element("entrainement-direct"))
        verifier(x, "sante")
    }

    func testMesDonnees() throws {
        try copies()
        let f = Fichiers()
        var x = try page(DonneesPage(fichiers: f))
        x.jusqua("trois copies") { x.contient(String(localized: "\(3) copies gardées")) }
        verifier(x, "donnees")
        // Une demande depuis la page poussée ouvre le seul sélecteur, avec le bon type
        x.toucher("importer-fichier")
        XCTAssertTrue(f.ouvert); XCTAssertEqual(f.choix, .sauvegarde)
        f.importer("pas une sauvegarde", fichier: false, s)
        XCTAssertEqual(f.resultat, .rate(fichier: false))
        x.jusqua("import raté") { x.contient(L("Import raté")) }
        verifier(x, "donnees-import-rate")
        f.importer(#"{"v":2,"logs":[{"id":"2026-12-01-lun","date":"2026-12-01","day":"lun","week":"A","entries":[]}]}"#, fichier: true, s)
        XCTAssertEqual(f.resultat, .reussi(1))
        x.jusqua("import réussi") { x.contient(L("1 séance importée")) }
        x.fermer()
        x = try page(AutoBackupPage(fichiers: f))
        x.jusqua("dernière copie") { !x.contient(L("Première copie après ta prochaine séance")) }
        verifier(x, "sauvegarde-auto")
        x.toucher("sauvegarde-dossier")
        XCTAssertEqual(f.choix, .dossier)
        x.fermer()
        x = try page(RestoreView())
        x.jusqua("copie nommée") { x.elements.contains { $0.accessibilityLabel?.contains(String(localized: "Après \(P.day("sam").titleL)")) == true } }
        verifier(x, "restaurer")
        x.fermer()
        Sauvegarde.forget()
        f.dossier = nil
        verifier(try page(AutoBackupPage(fichiers: f)), "sauvegarde-vide")
    }

    func testExporterEtEffacer() throws {
        verifier(try fige(ExportSheet()), "exporter")
        let x = try fige(ResetSheet())
        verifier(x, "effacer")
        x.toucher("exporter-avant")
        x.jusqua("l'export s'ouvre") { x.element("exporter-selection") != nil }
    }

    /// Une copie porte le nom de la séance finie juste avant, sinon seulement sa date
    func testSeanceDUneCopie() {
        var l = LogItem(id: "a", date: "2026-12-10", day: "lun", week: "A", entries: [])
        l.end = jeudi
        XCTAssertEqual(Sauvegarde.seance(jeudi.addingTimeInterval(30), [l]), P.day("lun").titleL)
        XCTAssertNil(Sauvegarde.seance(jeudi.addingTimeInterval(3600), [l]))
        XCTAssertNil(Sauvegarde.seance(jeudi.addingTimeInterval(-3600), [l]))
        XCTAssertTrue(Sauvegarde.derniere(jeudi, now: jeudi) != Sauvegarde.derniere(jeudi, now: jeudi.addingTimeInterval(86_400)))
    }
}
