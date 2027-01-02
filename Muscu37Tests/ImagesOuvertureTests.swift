import SwiftUI
import XCTest
@testable import Muscu37

/// 2.20 : ouverture (lancement, retour, rattrapage, clôture), éditeur du programme, bibliothèque et résultat d'un exercice
extension ImagesTests {
    /// Dernière séance il y a `n` jours, avec des charges pour Haut 1, la séance suivante
    private func laissee(il y: Int) {
        let kg = ["devInc": 20.0, "tirageHoriz": 40, "facePull": 25, "curlBarre": 20]
        let e = P.defaultDays[0].plan.flatMap { b in b.ex.filter { kg[$0] != nil }.map { Entry(ex: $0, fmt: P.fmt(b, upper: true, week: "A"), kg: kg[$0]!, ok: true, res: "ok") } }
        s.data.logs = [LogItem(id: "avant", date: D.string(Date().addingTimeInterval(Double(-y) * 86_400)), day: "sam", week: "B", entries: e)]
    }

    func testLancement() throws {
        let x = try ecran(SplashView())
        x.attendre(1)
        verifier(x, "lancement")
    }

    /// Le conseil s'ouvre à part : « Garder » ne change rien, « Appliquer » baisse les charges du jour
    func testReductionDesCharges() throws {
        laissee(il: 25)
        XCTAssertEqual(s.nextDayId(), "lun")
        verifier(try ecran(ReductionSheet(days: 25) {}), "reduction")
        let x = try ecran(ReturnSheet(days: 25) { _ in })
        x.toucher("charges-reduites")
        x.jusqua("le conseil s'ouvre") { x.element("appliquer-reduction") != nil }
        x.toucher("reduction-plus")
        x.jusqua("réglable dès la première fois") { self.texte(x) == String(localized: "\(15) %") }
        x.toucher("reduction-moins")
        x.toucher("reduction-moins")
        x.jusqua("et dans l'autre sens") { self.texte(x) == String(localized: "\(5) %") }
        x.toucher(L("Garder mes charges"))
        x.jusqua("le conseil se ferme") { x.element("appliquer-reduction") == nil }
        XCTAssertTrue(s.draft("lun", s.week).kg.isEmpty)
        x.toucher("charges-reduites")
        x.toucher("appliquer-reduction")
        x.jusqua("la fenêtre du retour le dit") { x.contient(L("Charges baissées pour aujourd'hui. Tu peux toujours les modifier.")) }
        XCTAssertEqual(s.draft("lun", s.week).kg["facePull|cl"], 22.5)
    }

    func testReductionReglableApres20Semaines() throws {
        laissee(il: 150)
        let x = try ecran(ReductionSheet(days: 150) {})
        let pct = try XCTUnwrap(Store.detrainPct(days: 150))
        XCTAssertEqual(texte(x), String(localized: "\(pct) %"))
        x.toucher("reduction-plus")
        x.jusqua("+ 5 %") { self.texte(x) == String(localized: "\(pct + 5) %") }
    }
    private func texte(_ x: Ecran) -> String? { x.element("reduction")?.accessibilityLabel }

    /// Étapes cochées : leurs charges se corrigent sur place, et le bouton rouge dit où on reprend
    func testRattrapageCoche() throws {
        var d = Draft()
        d.started = Date().addingTimeInterval(-3600); d.touche = d.started
        s.data.drafts[Store.today() + "lunA"] = d
        let x = try ecran(CatchUpSheet(c: CatchUp(day: "lun", week: "A", away: 3600, blocks: [1, 2, 3, 4, 5])) { _ in })
        x.toucher("rattrapage-1")
        x.toucher("rattrapage-2")
        x.jusqua("la charge est modifiable") { x.element("rattrapage-kg-curlBarre") != nil }
        XCTAssertEqual(x.element("rattrapage-continuer")?.accessibilityLabel, String(localized: "Reprendre à l'étape \(4)"))
        verifier(x, "rattrapage-coche")
    }

    /// Séance fermée toute seule : une phrase, au lieu du cadre orange
    func testResumeClotureAutomatique() throws {
        s.maintenant = { [jeudi] in jeudi }
        let blocs = P.day("lun").blocks("A")
        var l = LogItem(id: "auto", date: D.string(jeudi), day: "lun", week: "A", entries: blocs.prefix(3).enumerated().flatMap { i, b in
            b.ex.map { Entry(ex: $0, fmt: P.fmt(b, upper: true, week: "A"), kg: 20, ok: i < 2, step: i, res: i < 2 ? "ok" : "skip") }
        })
        l.start = jeudi; l.end = jeudi.addingTimeInterval(21_600); l.auto = true
        s.data.logs = [l]
        let x = try fige(SessionSummarySheet(log: l))
        XCTAssertTrue(x.contient(L("Enregistrée telle quelle. Tu peux encore la corriger.")))
        verifier(x, "resume-auto")
    }

    // MARK: Éditeur, bibliothèque

    /// La roue ouvre les réglages sous la liste ; un changement fait demander avant de fermer
    func testEditeurEtSaRoue() throws {
        var x = try ecran(ProgramEditor(initialDay: "lun"))
        verifier(x, "editeur")
        x.fermer()
        var jours = P.defaultDays
        jours[1].plan = [Block(kind: .heavy, ex: ["superSquat"]), Block(kind: .k37, ex: ["hipThrust"], week: "A"), Block(kind: .k37, ex: ["presse"], week: "B")]
        s.setProgram(jours)
        x = try ecran(ProgramEditor(initialDay: "mar"))
        x.toucher("regler-1")
        x.jusqua("les réglages de l'étape 2") { x.element("retirer-hipThrust") != nil }
        verifier(x, "editeur-etape")
        x.toucher("retirer-hipThrust")
        x.choisir(L("Retirer du programme"))
        x.jusqua("l'étape est vide") { x.contient(L("Choisir un exercice")) }
        x.jusqua("la question de l'exercice est partie") { x.alerte == nil }
        x.attendre(0.6)
        x.toucher("annuler-formulaire")
        x.jusqua("la question") { x.alerte != nil }
        XCTAssertEqual(x.alerte?.title, L("Quitter sans enregistrer ?"))
        x.choisir(L("Continuer"))
        XCTAssertEqual(s.program[1].plan[1].ex, ["hipThrust"], "rien n'est écrit")
        x.toucher("enregistrer-programme")
        XCTAssertEqual(s.program[1].plan.count, 2, "l'étape vide disparaît")
    }

    func testBibliotheque() throws {
        let x = try fige(ExerciseLibrary(title: L("Nouvelle étape"), bikeTypes: true) { _ in })
        verifier(x, "bibliotheque")
        // Chaque exercice livré a son dessin
        for ex in P.groups.flatMap(\.ex) { XCTAssertTrue(ExerciseAnimation.available(ex), ex) }
    }

    func testNouvelExercice() throws {
        verifier(try ecran(NouvelExercice { _ in }), "nouvel-exercice")
    }

    // MARK: Résultat

    /// Force en partie : 4 séries, ressenti et raison ; 3/7 en partie : un compteur par cycle, le 2e peut rester vide
    func testResultat() throws {
        var x = try fige(ResultSheet(target: ResultTarget(day: "lun", week: "A", block: 0, ex: "devInc")))
        x.toucher("option-part")
        x.toucher("ressenti-1")
        x.toucher(L("Manque de temps"))
        XCTAssertEqual(x.element("resultat-series")?.accessibilityLabel, "3")
        verifier(x, "resultat")
        x.toucher("enregistrer-resultat")
        let r = try XCTUnwrap(s.draft("lun", "A").res["devInc|4×5"])
        XCTAssertEqual(r.state, "part"); XCTAssertEqual(r.last, [3]); XCTAssertEqual(r.feel, 1); XCTAssertEqual(r.why, "Manque de temps")
        x.fermer()
        x = try fige(ResultSheet(target: ResultTarget(day: "lun", week: "A", block: 1, ex: "poulPecs")).frame(width: 320), hauteur: 667)
        x.toucher("option-part")
        x.toucher("resultat-cycle-1-moins")
        for _ in 0..<4 { x.toucher("resultat-cycle-2-moins") }
        verifier(x, "resultat-37-petit")
        x.toucher("fermer")
        x.choisir(L("Continuer"))
        x.toucher("enregistrer-resultat")
        XCTAssertEqual(s.draft("lun", "A").res["poulPecs|37"]?.last, [6], "2e cycle pas commencé")
    }

    func testResultatNonFaitGrandTexte() throws {
        let x = try fige(ResultSheet(target: ResultTarget(day: "lun", week: "A", block: 0, ex: "tirageHoriz")).environment(\.dynamicTypeSize, .accessibility2))
        x.toucher("option-skip")
        verifier(x, "resultat-non-fait-grand-texte")
    }

    func testBarreAnnuler() throws {
        let ui = UIState()
        ui.annulable(L("Exercice retiré"), s) {}
        verifier(try ecran(AnnulationBar(annulation: try XCTUnwrap(ui.annulation)).padding(.horizontal, 16).frame(maxHeight: .infinity).background(T.bg), hauteur: 200, ui: ui), "annuler")
    }
}
