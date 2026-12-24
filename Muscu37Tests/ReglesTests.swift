import XCTest
@testable import Muscu37

/// Règles vérifiées jusque-là par le robot : programme, bibliothèque, tempo, calendrier, absences (le coach : ReglesCoachTests)
@MainActor
final class ReglesTests: XCTestCase {
    private var s: Store { Store.shared }
    private var garde = DataFile()
    private var tempo: [String: [Double]] = [:]

    override func setUp() async throws {
        garde = s.data
        tempo = Tempo.echantillons()
        s.data = DataFile()
        s.applyProgram()
    }
    override func tearDown() async throws {
        s.data = garde
        s.applyProgram()
        s.save()
        Tempo.remplacer(tempo)
    }

    /// Étape 2 de Haut A : écarté à la poulie et curl à la barre, en 3/7
    private var etape2: Block { P.day("lun").blocks("A")[1] }

    // MARK: Programme

    /// Aujourd'hui : retirer un exercice pour la séance du jour, puis « Remettre »
    func testRetirerAujourdhuiPuisRemettre() throws {
        let avant = P.program, b = etape2
        XCTAssertEqual(b.ex, ["poulPecs", "curlBarre"])
        s.editer("lun", week: "A") { p, jour in Edition.retirer("poulPecs", de: b.id, &p, jour: jour) }
        XCTAssertEqual(etape2.ex, ["curlBarre"])
        XCTAssertEqual(etape2.base, b.id, "Pastille « Modifiée aujourd'hui »")
        XCTAssertEqual(P.day("lun").blocks("A", on: "2099-01-05")[1].ex, b.ex, "Les autres séances gardent l'exercice")
        XCTAssertEqual(P.day("jeu"), avant.first { $0.id == "jeu" })
        let relu = try JSONDecoder().decode(DataFile.self, from: Data(contentsOf: s.url))
        XCTAssertEqual(relu.program, P.program, "Enregistré tout de suite")
        let duJour = etape2.id
        s.editer("lun", week: "A") { p, _ in Edition.remettre(duJour, &p) }
        XCTAssertEqual(P.program, avant)
    }

    /// Éditeur : le programme d'usine ne remplace le programme modifié qu'avec « Enregistrer »
    func testProgrammeDUsine() {
        var modifie = s.program
        Edition.retirer("poulPecs", de: modifie[0].plan[1].id, &modifie[0].plan, jour: nil)
        XCTAssertEqual(etape2.ex, ["poulPecs", "curlBarre"], "Rien ne change avant « Enregistrer »")
        s.enregistrerProgramme(modifie, usine: false)
        XCTAssertEqual(etape2.ex, ["curlBarre"])
        // Usine, puis une étape retirée avant d'enregistrer : le changement est gardé
        var retouche = P.defaultDays
        retouche[0].plan.removeLast()
        s.enregistrerProgramme(retouche, usine: true)
        XCTAssertEqual(P.program, retouche)
        s.enregistrerProgramme(P.defaultDays, usine: true)
        XCTAssertNil(s.data.program)
        XCTAssertEqual(P.program, P.defaultDays)
    }

    /// Bibliothèque : les deux vélos sont proposés pour une nouvelle étape ; ajoutés au programme, ils finissent la séance en cardio
    func testAjouterLesDeuxVelos() {
        XCTAssertEqual(ExerciseLibrary.liste(L("Cardio"), velos: true, perso: []), ["velo", P.veloF])
        XCTAssertEqual(ExerciseLibrary.liste(L("Cardio"), velos: false, perso: []), ["velo"], "Superset ou remplacement : un seul vélo")
        XCTAssertEqual(ExerciseLibrary.liste(L("Tous"), recherche: P.name(P.veloF, fmt: "cardio"), velos: true, perso: []), [P.veloF])
        let n = P.day("mar").blocks("A").count
        s.editer("mar", week: "A") { p, _ in
            p.append(P.newStep("velo", only: nil))
            p.append(P.newStep(P.veloF, only: nil))
        }
        let ajoutes = Array(P.day("mar").blocks("A").dropFirst(n))
        XCTAssertEqual(ajoutes.map(\.kind), [.cardio, .cardio])
        XCTAssertEqual(ajoutes.map(\.fractionne), [false, true])
        XCTAssertTrue(P.subtitle(ajoutes[0], fmt: "").contains(L(" · allure tranquille")))
        XCTAssertTrue(P.subtitle(ajoutes[1], fmt: "").contains(String(localized: "\(6) × (1 min fort, 1 min facile) · ")))
    }

    /// Exercice créé « un côté à la fois », ajouté au programme : le coach fait la gauche puis la droite
    func testCreerExerciceUnCote() throws {
        XCTAssertNil(s.addCustom("   ", unCote: true), "Il faut un nom")
        XCTAssertTrue(s.data.customEx.isEmpty)
        let id = try XCTUnwrap(s.addCustom("Fente test", unCote: true)), b = etape2
        XCTAssertEqual(P.name(id), "Fente test")
        XCTAssertEqual(ExerciseLibrary.liste(L("Mes exercices"), velos: false, perso: s.data.customEx.keys.sorted()), [id])
        s.editer("lun", week: "A") { p, _ in
            Edition.retirer("poulPecs", de: b.id, &p, jour: nil)
            Edition.ajouter(id, a: b.id, &p, jour: nil)
        }
        XCTAssertEqual(etape2.ex, ["curlBarre", id])
        let series = P.steps(etape2, fmt: "37").filter(\.work)
        XCTAssertEqual(series.filter { $0.ex == id }.map(\.cote), (0..<10).flatMap { _ in [Cote.gauche, .droite] })
        XCTAssertTrue(series.filter { $0.ex == "curlBarre" }.allSatisfy { $0.cote == nil })
    }

    // MARK: Tempo

    /// Remis à zéro un par un : l'exercice n'est plus « connu » (plus de bouton ni de ligne) et sort de la liste, les autres restent
    func testTempoRemisAZeroUnParUn() {
        Tempo.remplacer(["poulPecs": [3.4], "curlBarre": [3.1], "legExt": [3.9]])
        var restants: Set<String> = ["poulPecs", "curlBarre", "legExt"]
        for x in ["poulPecs", "curlBarre", "legExt"] {
            XCTAssertTrue(Tempo.connu(x), x)
            let depart = Tempo.depart(x)
            Tempo.reinitialiser(x)
            restants.remove(x)
            XCTAssertFalse(Tempo.connu(x), x)
            XCTAssertEqual(Set(Tempo.echantillons().keys), restants)
            XCTAssertEqual(Tempo.secondes(x), depart, accuracy: 0.001, "Il repart du tempo annoncé dans la question")
        }
    }

    // MARK: Calendrier, absences

    /// Période précédente ou suivante : hors de la période actuelle (lien de retour affiché), dans les 4 vues
    func testCalendrierPrecedentSuivant() {
        let now = D.date("2026-12-24").addingTimeInterval(12 * 3600)
        for vue in 0...3 {
            XCTAssertTrue(CalendarCard.actuelle(now, vue: vue, now: now), "vue \(vue)")
            let prec = CalendarCard.deplacer(now, vue: vue, -1), suiv = CalendarCard.deplacer(now, vue: vue, 1)
            XCTAssertLessThan(prec, now)
            XCTAssertGreaterThan(suiv, now)
            XCTAssertFalse(CalendarCard.actuelle(prec, vue: vue, now: now), "vue \(vue)")
            XCTAssertFalse(CalendarCard.actuelle(suiv, vue: vue, now: now), "vue \(vue)")
            XCTAssertTrue(CalendarCard.actuelle(CalendarCard.deplacer(prec, vue: vue, 1), vue: vue, now: now), "vue \(vue)")
        }
        // Le 31 : le mois d'avant est février, pas « 31 jours plus tôt »
        XCTAssertEqual(D.string(CalendarCard.deplacer(D.date("2027-03-31"), vue: 2, -1)), "2027-02-28")
    }

    /// Absence enregistrée : en cours aujourd'hui, modifiée sans doublon, rangée par date, supprimée
    func testAbsenceEnregistreeModifieeSupprimee() {
        func jour(_ n: Int) -> String { D.string(Calendar.current.date(byAdding: .day, value: n, to: Date())!) }
        var a = Absence(start: jour(0), end: jour(7), kind: "vacances")
        s.saveAbsence(a)
        XCTAssertEqual(s.absence(on: Date())?.id, a.id)
        a.kind = "blessure"
        s.saveAbsence(a)
        XCTAssertEqual(s.data.absences.map(\.kind), ["blessure"], "Modifiée, pas ajoutée une 2e fois")
        let passee = Absence(start: jour(-20), end: jour(-15), kind: "vacances")
        s.saveAbsence(passee)
        XCTAssertEqual(s.data.absences.map(\.id), [passee.id, a.id])
        s.removeAbsence(a.id)
        XCTAssertNil(s.absence(on: Date()))
        XCTAssertEqual(s.data.absences.map(\.id), [passee.id])
    }
}
