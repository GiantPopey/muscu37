import SwiftUI
import XCTest
@testable import Muscu37

/// Écrans affichés seuls, comparés à leur image validée (`References/`, une par langue : la CI relance cette classe en français).
/// Chaque test garde aussi la vérification d'effet du parcours du robot qu'il remplace.
@MainActor
final class ImagesTests: XCTestCase {
    var s: Store { Store.shared }
    var e: CoachEngine { CoachEngine.shared }
    private let u = UserDefaults.standard
    private var garde = DataFile()
    private var reglages: [String: Any?] = [:]
    private var photos: [URL: Data?] = [:]
    private var ecrans: [Ecran] = []
    /// Jeudi 10 décembre 2026, midi : « aujourd'hui » pour la flamme
    let jeudi = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12))!
    /// Ligne « jeudi 10 déc. · Semaine A » de l'en-tête : elle change chaque jour
    private let dateEnTete = CGRect(x: 14, y: 60, width: 296, height: 30)

    override func setUp() async throws {
        continueAfterFailure = true
        garde = s.data
        for k in ["auto37", "tempoAdj", "tempo37", "warmup", "memoVisible", "accueilPleinEcran", "reposVu", "voixCoach", "voixEncouragements", "relTone"] { reglages.updateValue(u.object(forKey: k), forKey: k); u.removeObject(forKey: k) }
        for f in [s.photoURL, s.photoOriginalURL] { photos.updateValue(try? Data(contentsOf: f), forKey: f) }
        s.data = DataFile()
        s.data.profile.name = "Yen"
        s.data.cycleWeek = "A"
        s.data.cardioAjoute = true
        s.applyProgram()
    }

    override func tearDown() async throws {
        ecrans.forEach { $0.fermer() }
        ecrans = []
        if e.active { e.quit() }
        Ecran.accessibilite(false)
        s.maintenant = { Date() }
        for (k, v) in reglages { if let v { u.set(v, forKey: k) } else { u.removeObject(forKey: k) } }
        for (f, d) in photos { if let d { try? d.write(to: f) } else { try? FileManager.default.removeItem(at: f) } }
        s.data = garde
        s.applyProgram()
        s.save()
    }

    func ecran(_ v: some View, hauteur: CGFloat = 852, ui: UIState = UIState()) throws -> Ecran {
        let x = try Ecran(v, hauteur: hauteur, ui: ui)
        ecrans.append(x)
        return x
    }

    /// Séances parfaites, n jours avant `jour` pour chaque n gardé (mêmes données que le robot, date choisie)
    func seances(_ jour: Date, avant ns: [Int]) -> [LogItem] {
        let toutes = Store.seancesDeTest(jours: 30)
        return ns.sorted(by: >).map { n in
            var l = toutes[30 - n]
            l.date = D.string(Calendar.current.date(byAdding: .day, value: -n, to: jour)!)
            l.id = l.date + "-" + l.day
            return l
        }
    }

    // MARK: Comparaison

    /// La comparaison voit un texte coupé et un bouton absent, pas une couleur à peine différente
    func testLaComparaisonVoitUnEcart() throws {
        func image(_ titre: String, bouton: Bool = true, fond: Double = 1) throws -> UIImage {
            try ecran(VStack { Text(titre).font(.headline); if bouton { Button("OK") {}.buttonStyle(PrimaryButton()) } }
                .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(white: fond)), hauteur: 300).image()
        }
        let a = try image("Terminer et enregistrer")
        XCTAssertEqual(Pixels.ecart(a, try image("Terminer et enregistrer")).nombre, 0)
        XCTAssertLessThanOrEqual(Pixels.ecart(a, try image("Terminer et enregistrer", fond: 0.98)).nombre, Pixels.maximum)
        XCTAssertGreaterThan(Pixels.ecart(a, try image("Terminer et enre…")).nombre, Pixels.maximum)
        XCTAssertGreaterThan(Pixels.ecart(a, try image("Terminer et enregistrer", bouton: false)).nombre, Pixels.maximum)
    }

    // MARK: Flamme (FlammeTests, testAcheterUnGlacon)

    private func flamme(_ nom: String, avant ns: [Int], achat: Int? = nil) throws -> Ecran {
        s.maintenant = { [jeudi] in jeudi }
        s.data.logs = seances(jeudi, avant: ns)
        if let achat { s.data.achatsGlacons = [jeudi.addingTimeInterval(Double(-achat) * 86_400)] }
        // Flamme figée directement : s'en remettre à l'état du coach l'a laissée bouger pendant la photo (25/12)
        FlammeView.figee = true
        defer { FlammeView.figee = false }
        let x = try ecran(SerieSheet(), hauteur: 1000)
        verifier(x, nom)
        XCTAssertNotNil(x.element("serie-frise"), "frise des 28 jours")
        XCTAssertTrue(x.contient(L("Comment ça marche")))
        return x
    }
    private func texte(_ x: Ecran, _ id: String) -> String { x.element(id)?.accessibilityLabel ?? "" }

    func testFlammeAllumee() throws {
        let x = try flamme("flamme-allumee", avant: Array(stride(from: 30, through: 2, by: -2)))
        XCTAssertEqual(s.serie.jours, 31)
        XCTAssertTrue([.normale, .halo].contains(s.serie.etat))
        XCTAssertTrue(texte(x, "serie-titre").contains("31"))
        XCTAssertFalse(texte(x, "serie-echeance").isEmpty)
    }

    func testFlammeEnDanger() throws {
        let x = try flamme("flamme-danger", avant: Array(stride(from: 30, through: 8, by: -2)) + [4])
        XCTAssertEqual(s.serie.etat, .faible)
        XCTAssertEqual(s.serie.jours, 31)
        XCTAssertEqual(texte(x, "serie-titre"), String(localized: "\(String(localized: "\(31) jours")), en danger"))
        XCTAssertTrue(texte(x, "serie-echeance").contains("23") || texte(x, "serie-echeance").contains("11:59"), "dernier délai")
    }

    func testFlammeGlacee() throws {
        let x = try flamme("flamme-glacee", avant: Array(stride(from: 30, through: 12, by: -2)) + [8], achat: 20)
        XCTAssertEqual(s.serie.etat, .glace)
        XCTAssertEqual(s.serie.jours, 28)
        XCTAssertEqual(texte(x, "serie-titre"), String(localized: "\(String(localized: "\(28) jours")), glacée"))
        XCTAssertFalse(texte(x, "serie-echeance").isEmpty)
    }

    /// Une séance : pas encore de flamme. 320 XP : le glaçon s'achète, le niveau d'arrivée est annoncé, 300 XP partent
    func testFlammeAvecUneSeanceEtAchatDUnGlacon() throws {
        let x = try flamme("flamme-une", avant: [2])
        XCTAssertEqual(s.serie.etat, .eteinte)
        XCTAssertEqual(s.serie.sept, 1)
        XCTAssertEqual(texte(x, "serie-titre"), L("Pas encore de flamme"))
        let avant = s.progression
        XCTAssertEqual(avant.level, 2)
        x.toucher("serie-acheter-glacon")
        x.jusqua("question d'achat") { x.alerte != nil }
        XCTAssertEqual(x.alerte?.message, String(localized: "Si ta flamme décroche sans rattrapage possible, un glaçon la protège 5 jours. Tu passeras au niveau \(1), sans perdre ton rang."))
        x.choisir(L("Acheter"))
        XCTAssertEqual(s.data.achatsGlacons.count, 1)
        XCTAssertEqual(s.progression.xp, avant.xp - Series.prixGlacon)
        XCTAssertEqual(s.progression.level, 1)
        XCTAssertFalse(s.acheterGlacon(), "il faut de nouveau 300 XP")
        x.jusqua("ce qui manque pour le suivant") { x.contient(L("Bientôt un glaçon")) }
        x.fermer()
        _ = try flamme("glacon-achete", avant: [2], achat: 1)
    }

    // MARK: Boutons de l'en-tête, Rangs, mémo, photo (AuditBoutonsTests)

    /// App entière : la flamme, le « ? » et le chiffre du niveau ouvrent chacun leur écran, et il se ferme
    func testBoutonsDeLEnTete() throws {
        s.data.logs = seances(Date(), avant: [2])
        let x = try ecran(RootView())
        x.jusqua("écran d'accueil") { x.element("demarrer") != nil }
        x.attendre(1.5)   // l'écran de lancement s'efface
        x.toucher("serie")
        x.jusqua("feuille de la flamme") { x.element("serie-titre") != nil }
        x.toucher("fermer")
        x.jusqua("la feuille se ferme") { x.element("serie-titre") == nil }
        x.toucher("aide")
        x.jusqua("le mémo s'ouvre") { x.contient(L("La méthode 3/7")) }
        x.toucher(L("Fermer"))
        x.jusqua("le mémo se ferme") { !x.contient(L("La méthode 3/7")) }
        x.toucher("niveau")
        x.jusqua("les Rangs s'affichent") { x.element("rang-1") != nil }
    }

    func testRangs() throws {
        s.maintenant = { [jeudi] in jeudi }
        s.data.logs = seances(jeudi, avant: Array(stride(from: 30, through: 2, by: -2)))
        s.choisirDefi()   // comme à l'ouverture de l'app
        verifier(try ecran(RanksView()), "rangs")
    }

    /// Fermé, l'essentiel tient sur un écran ; chaque règle s'ouvre au toucher
    func testMemo() throws {
        let x = try ecran(MemoView())
        verifier(x, "memo")
        XCTAssertFalse(x.contient(L("Le coach les chronomètre pour toi.")))
        x.toucher("memo-repos")
        x.jusqua("la règle s'ouvre") { x.contient(L("Le coach les chronomètre pour toi.")) }
        x.toucher("memo-repos")
        x.jusqua("et se referme") { !x.contient(L("Le coach les chronomètre pour toi.")) }
        x.fermer()
        verifier(try ecran(MemoView(ouvertes: Set(MemoView.Regle.allCases)), hauteur: 1500), "memo-ouvert")
    }

    /// Toucher la photo ouvre le recadrage ; « Annuler » ne change rien, « Choisir » enregistre la photo recadrée
    func testPhotoRecadrer() throws {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 800), format: f).image { c in
            UIColor.systemTeal.setFill(); c.fill(CGRect(x: 0, y: 0, width: 600, height: 800))
            UIColor.systemPink.setFill(); c.cgContext.fillEllipse(in: CGRect(x: 150, y: 200, width: 300, height: 300))
        }
        let origine = try XCTUnwrap(photo.jpegData(compressionQuality: 0.8))
        try origine.write(to: s.photoURL)
        try origine.write(to: s.photoOriginalURL)
        s.data.profile.hasPhoto = true
        verifier(try ecran(CropView(image: photo)), "photo-recadrage")
        let x = try ecran(ProfileView())
        let ouvrir = {
            x.toucher(L("Photo de profil"))
            x.jusqua("toucher la photo ouvre le recadrage") { x.element("choisir-cadrage") != nil }
        }
        ouvrir()
        x.toucher(L("Annuler"))
        x.jusqua("Annuler ferme le recadrage") { x.element("choisir-cadrage") == nil }
        XCTAssertEqual(try Data(contentsOf: s.photoURL), origine)
        ouvrir()
        x.toucher("choisir-cadrage")
        x.jusqua("Choisir ferme le recadrage") { x.element("choisir-cadrage") == nil }
        let i = try XCTUnwrap(UIImage(contentsOfFile: s.photoURL.path))
        XCTAssertEqual(i.size.width, i.size.height, "carré")
        XCTAssertEqual(try Data(contentsOf: s.photoOriginalURL), origine, "l'original est gardé")
        verifier(try ecran(LevelAvatar(size: 116), hauteur: 300), "photo-recadree")
    }

    // MARK: Aujourd'hui (testLigneDerniereSeance, SeanceFeuillesTests)

    func testSeancePassee() throws {
        verifier(try fige(LogEditor(log: seancePassee())), "seance-passee")
    }

    func testChargesARevoir() throws {
        let b = P.defaultDays[0].plan[0], f = P.fmt(b, upper: true, week: "A")
        s.data.logs = [LogItem(id: "test-charges", date: D.string(Date().addingTimeInterval(-2 * 86_400)), day: "sam", week: "B",
                               entries: b.ex.map { Entry(ex: $0, fmt: f, kg: 40, ok: true, step: 0, res: "ok", feel: 0) })]
        XCTAssertEqual(s.advices(day: P.day("lun"), week: "A").count, 2)
        let x = try ecran(TodayView(), hauteur: 680), carte = String(localized: "\(2) charges à revoir")
        verifier(x, "charges-carte", masques: [dateEnTete])
        // Dans l'étape dépliée, le conseil est un bouton
        let e = try fige(TodayView())
        e.toucher("etape-0")
        e.attendre(1.5)   // la page finit de défiler
        verifier(e, "charges-etape", masques: [dateEnTete])
        // Un seul toucher applique la charge conseillée
        let c = try XCTUnwrap(s.advices(day: P.day("lun"), week: "A").first)
        e.toucher("conseil-\(c.ex)")
        e.jusqua("la charge est appliquée, le conseil disparaît") { e.element("conseil-\(c.ex)") == nil }
        XCTAssertEqual(s.draft("lun", "A").kg[c.key], c.to)
        s.data.drafts = [:]
        e.fermer()
        verifier(try ecran(AdviceSheet(dayId: "lun", week: "A")), "charges-fiche")
        XCTAssertTrue(x.contient(carte))
        x.toucher("charges-a-revoir")
        x.toucher(String(localized: "Garder \(nf(40))"))
        x.jusqua("la charge est gardée") { x.contient(L("Charge gardée")) }
        XCTAssertTrue(s.draft("lun", "A").kg.isEmpty, "rien ne change sans accord")
        x.toucher(L("Terminé"))
        x.jusqua("la carte disparaît") { !x.contient(carte) }
        XCTAssertTrue(s.draft("lun", "A").advised)
    }

    func testRetourApresUnePause() throws {
        s.data.logs = seances(Date(), avant: Array(25...30))
        XCTAssertTrue(s.needsReturnPrompt)
        verifier(try ecran(ReturnSheet(days: 25) { _ in }), "retour")
        let x = try ecran(TodayView()), titre = String(localized: "\(25) jours sans séance")
        x.jusqua("la question s'affiche") { x.contient(titre) }
        x.toucher("fermer")
        x.jusqua("elle se ferme") { !x.contient(titre) }
        XCTAssertNotNil(x.element("demarrer"))
        XCTAssertFalse(s.needsReturnPrompt, "une fois par jour")
    }

    /// Rien fait pendant l'absence : un seul toucher rouvre le coach, à la première étape pas encore faite
    func testReprendreSansRienCocher() throws {
        let b = P.defaultDays[0].plan[0], f = P.fmt(b, upper: true, week: "A"), t = Date().addingTimeInterval(-3600)
        var d = Draft()
        d.started = t; d.touche = t
        for x in b.ex { d.res[x + "|" + f] = ExRes(state: "ok") }
        s.data.drafts[Store.today() + "lunA"] = d
        verifier(try ecran(CatchUpSheet(c: CatchUp(day: "lun", week: "A", away: 3600, blocks: [1, 2, 3, 4, 5])) { _ in }), "rattrapage")
        let x = try ecran(TodayView())
        x.jusqua("la feuille s'ouvre") { x.element("rattrapage-continuer") != nil }
        XCTAssertEqual(texte(x, "rattrapage-continuer"), L("Reprendre où j'en étais"))
        x.toucher("rattrapage-continuer")
        x.jusqua("le coach reprend") { self.e.active }
        XCTAssertEqual(e.dayId, "lun")
        XCTAssertEqual(e.blockIndex, 1)
        XCTAssertEqual(e.at, 0)
        XCTAssertNotNil(e.compte)
        XCTAssertTrue(s.draft("lun", "A").declared.isEmpty)
    }

    /// La question nomme les deux séances ; abandonner la première lance la seconde et la laisse restaurable
    func testAutreSeanceEnCours() throws {
        let b = P.defaultDays[0].plan[0], f = P.fmt(b, upper: true, week: "A")
        var d = Draft()
        d.started = Date(); d.touche = Date()
        for x in b.ex { d.res[x + "|" + f] = ExRes(state: "ok") }
        s.data.drafts[Store.today() + "lunA"] = d
        let ui = UIState(), x = try ecran(TodayView(), ui: ui)
        launchCoach(store: s, ui: ui, day: P.day("jeu"), week: "A", block: 0)
        XCTAssertFalse(e.active, "rien ne démarre avant la réponse")
        XCTAssertEqual(ui.conflict?.openDay, "lun")
        x.jusqua("la question s'affiche") { x.alerte != nil }
        XCTAssertEqual(x.alerte?.title, String(localized: "\(P.day("lun").titleL) est en cours"))
        XCTAssertTrue(x.alerte?.message?.contains(P.day("jeu").titleL) == true)
        verifier(x, "autre-seance", masques: [dateEnTete])
        x.choisir(L("L'abandonner (restaurable 24 h)"))
        XCTAssertTrue(e.active)
        XCTAssertEqual(e.dayId, "jeu")
        XCTAssertEqual(s.data.abandon?.day, "lun")
        e.quit()
        x.jusqua("Haut 1 est restaurable") { x.element("restaurer-seance") != nil }
    }

    // MARK: Réglage des séries automatiques, échauffement

    func testReglageSeriesAuto() throws {
        Tempo.auto = true
        var x = try ecran(NavigationStack { SessionSettingsView() })
        XCTAssertEqual(x.element("reglage-auto37")?.accessibilityValue, "1", "même option que l'interrupteur du coach")
        func tempo(_ v: Double) -> Bool { x.contient(String(localized: "\(nf(v)) s")) }
        x.jusqua("tempo de départ") { tempo(4) }
        u.set(0.5, forKey: "tempoAdj")
        x.jusqua("le réglage décale le tempo") { tempo(4.5) }
        verifier(x, "reglage-seance")
        x.toucher("reinitialiser-tempo")
        x.choisir(L("Annuler"))
        XCTAssertEqual(Tempo.ajuste, 0.5, "Annuler ne change rien")
        x.fermer()
        x = try ecran(NavigationStack { SessionSettingsView() })
        x.toucher("reinitialiser-tempo")
        x.choisir(L("Réinitialiser"))
        x.jusqua("tout repart de 4 s") { tempo(4) }
        XCTAssertEqual(Tempo.ajuste, 0)
    }

    func testEchauffementChronoQuiMonteEtFait() throws {
        // Début dans une heure : la durée de séance affichée reste à 0:00
        var d = Draft()
        d.started = Date().addingTimeInterval(3600)
        s.data.drafts[Store.today() + "lunA"] = d
        e.start(day: "lun", week: "A", block: 0, warm: true)
        e.minimized = true
        let x = try ecran(CoachView())
        x.jusqua("échauffement du haut du corps") { x.contient(L("Haut du corps · 5 à 10 min")) }
        XCTAssertFalse(e.warmTips.isEmpty)
        for t in e.warmTips { XCTAssertTrue(x.contient(t), "conseil affiché : \(t)") }
        XCTAssertFalse(x.contient("+15 s"), "pas de « +15 s » sur un chrono qui monte")
        let fin = try XCTUnwrap(e.end)
        XCTAssertEqual(e.chrono(fin.addingTimeInterval(-e.restTotal)), 0)
        XCTAssertEqual(e.chrono(fin.addingTimeInterval(-e.restTotal + 3)), 3, "le chrono monte")
        x.toucher("pause")
        XCTAssertTrue(e.isPaused)
        e.paused = e.restTotal - 222   // 3:42, comme la planche 72
        x.jusqua("en pause, sans consigne") { x.element("pause")?.accessibilityLabel == L("Reprendre") && !x.contient(L("Touche pour mettre en pause")) }
        verifier(x, "echauffement-pause")
        x.toucher("pause")
        x.toucher("echauffement-fait")
        x.jusqua("première vraie série") { x.element("fait") != nil }
        XCTAssertFalse(e.inWarmup)
        XCTAssertFalse(x.contient(L("Haut du corps · 5 à 10 min")), "l'échauffement est terminé")
        XCTAssertTrue(x.contient(P.name("devInc")))
    }

    // MARK: Langue (LangueAnglaiseTests)

    /// Accents français ou petits mots qui n'existent pas en anglais, sur chaque écran entier (fenêtre haute : rien à faire défiler)
    func testAucunTexteFrancaisEnAnglais() throws {
        try XCTSkipUnless(Bundle.main.preferredLocalizations.first == "en")
        let francais = try NSRegularExpression(
            pattern: "[éèêàâùûôîïçœ]|\\b(le|les|des|du|une|et|pour|avec|sans|séance|série|repos|semaine|jour|aujourd|fait|étape|toucher|réglages|rangs|progrès|profil|annuler|terminer|enregistrer|passer|ajouter|supprimer|modifier)\\b",
            options: [.caseInsensitive])
        s.data.logs = seances(Date(), avant: [2, 4, 6])
        var trouves: [String] = []
        func lire(_ nom: String, _ x: Ecran, au moins: Int = 8) {
            var lus: [String] = []
            x.jusqua("\(nom) : écran vide") { lus = x.textes; return lus.count >= moins }
            // « Chloé » est un prénom, dans toutes les langues
            for t in Set(lus).map({ $0.replacingOccurrences(of: "Chloé", with: "") }) where francais.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil { trouves.append("\(nom) : \(t)") }
        }
        let ecransFixes: [(String, AnyView)] = [
            ("aujourd'hui", AnyView(TodayView())), ("mémo", AnyView(MemoView())), ("rangs", AnyView(RanksView())),
            ("progrès", AnyView(ProgressScreen())), ("séries", AnyView(NavigationStack { VolumePage() })), ("poids", AnyView(NavigationStack { PoidsPage() })),
            ("profil", AnyView(ProfileView())), ("flamme", AnyView(SerieSheet())),
            ("rappels", AnyView(NavigationStack { RappelsView(demander: { false }) })), ("séance", AnyView(NavigationStack { SessionSettingsView() })),
            ("muscles", AnyView(MusclesDetailSheet(title: L("Muscles du jour"), primary: ["dorsaux"], support: ["biceps"]))),
            ("résultat", AnyView(ResultSheet(target: ResultTarget(day: "lun", week: "A", block: 0, ex: "devInc")))),
            ("retour", AnyView(ReturnSheet(days: 25) { _ in }))]
        for (nom, v) in ecransFixes {
            let x = try ecran(v, hauteur: 3500)
            lire(nom, x, au: 5)
            if nom == "résultat" { x.toucher("option-part"); lire("résultat en partie", x) }
            x.fermer()
        }
        for k in 0..<4 {
            let x = try ecran(ScrollView { CalendarCard(view: .constant(k), anchor: .constant(Date())) }, hauteur: 1600)
            lire("calendrier \(k)", x, au: 4)
            x.fermer()
        }
        // Coach : série, repos, pause, mini-barre
        e.start(day: "lun", week: "A", block: 0, warm: false)
        e.minimized = true
        let x = try ecran(CoachView())
        lire("coach, série", x)
        e.advance()
        x.attendre(0.4)
        lire("coach, repos", x)
        e.togglePause()
        x.jusqua("en pause") { x.element("pause")?.accessibilityLabel == L("Reprendre") }
        lire("coach, pause", x)
        lire("mini-barre", try ecran(MiniCoachBar(), hauteur: 200), au: 2)
        XCTAssertTrue(trouves.isEmpty, "Texte resté en français :\n" + trouves.joined(separator: "\n"))
    }
}
