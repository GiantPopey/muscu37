import SwiftUI
import XCTest
@testable import Muscu37

/// Boutons que plus aucun parcours du robot ne touche avant la publication : chacun ouvre ou change bien ce qu'il annonce
@MainActor
final class BoutonsTests: XCTestCase {
    private var s: Store { Store.shared }
    private var e: CoachEngine { CoachEngine.shared }
    private let u = UserDefaults.standard
    private var garde = DataFile()
    private var reglages: [String: Any?] = [:]
    private var ecrans: [Ecran] = []

    override func setUp() async throws {
        garde = s.data
        for k in ["memoVisible", "auto37"] { reglages.updateValue(u.object(forKey: k), forKey: k); u.removeObject(forKey: k) }
        s.data = DataFile()
        s.applyProgram()
    }
    override func tearDown() async throws {
        ecrans.forEach { $0.fermer() }
        ecrans = []
        if e.active { e.quit() }
        Ecran.accessibilite(false)
        for (k, v) in reglages { if let v { u.set(v, forKey: k) } else { u.removeObject(forKey: k) } }
        s.data = garde
        s.applyProgram()
        s.save()
    }
    private func ecran(_ v: some View, hauteur: CGFloat = 852) throws -> Ecran {
        let x = try Ecran(v, hauteur: hauteur)
        ecrans.append(x)
        return x
    }

    /// Réglages : ajouter une absence, masquer la bulle d'aide
    func testAbsenceEtBulleDAide() throws {
        var x = try ecran(NavigationStack { AbsencesView() })
        x.toucher("ajouter-absence")
        x.toucher("enregistrer-absence")
        x.jusqua("absence enregistrée") { self.s.data.absences.count == 1 }
        x.fermer()
        x = try ecran(NavigationStack { SettingsPage() }, hauteur: 1400)
        x.toucher("bouton-aide")
        x.jusqua("bulle d'aide masquée") { self.u.object(forKey: "memoVisible") as? Bool == false }
    }

    /// Éditeur : « Ajouter une étape » ouvre la bibliothèque ; le programme d'usine pose sa question et attend « Enregistrer »
    func testEditeurDuProgramme() throws {
        var jours = P.defaultDays
        jours[0].plan.removeLast()
        s.setProgram(jours)
        var x = try ecran(ProgramEditor(initialDay: "lun"), hauteur: 3000)
        x.toucher("ajouter-etape")
        x.jusqua("la bibliothèque s'ouvre") { x.contient(L("Créer mon exercice")) }
        x.fermer()
        x = try ecran(ProgramEditor(initialDay: "lun"), hauteur: 3000)
        x.toucher("programme-usine")
        x.choisir(L("Revenir au programme d'usine"))
        XCTAssertNotNil(s.data.program, "Rien n'est changé avant « Enregistrer »")
        x.toucher(L("Enregistrer"))
        x.jusqua("programme d'usine rétabli") { self.s.data.program == nil }
    }

    /// Nouvel exercice : « Créer » attend un nom, puis l'ajoute à la bibliothèque
    func testCreerUnExercice() throws {
        var cree: String?
        let x = try ecran(NouvelExercice { cree = $0 }.environment(s))
        x.toucher("nouvel-exercice-creer")
        XCTAssertNil(cree, "Sans nom, rien n'est créé")
        func champ(_ v: UIView) -> UITextField? { (v as? UITextField) ?? v.subviews.lazy.compactMap(champ).first }
        let nom = try XCTUnwrap(champ(x.fenetre))
        nom.becomeFirstResponder()
        nom.insertText("Fente test")
        x.attendre(0.3)
        x.toucher("nouvel-exercice-creer")
        x.jusqua("exercice créé") { cree != nil }
        XCTAssertEqual(P.name(try XCTUnwrap(cree)), "Fente test")
    }

    /// Coach : la fiche d'une série mène à cette série ou la recommence ; le rond « 5 » mène à la série de 5
    func testFicheDUneSerieEtRonds() throws {
        e.start(day: "lun", week: "A", block: 1, warm: false)
        let cible = e.seriesIndices[4]
        var x = try ecran(SeriesSheet(index: cible), hauteur: 300)
        x.toucher("aller-serie")
        XCTAssertEqual(e.at, cible)
        x.fermer()
        e.advance()
        x = try ecran(SeriesSheet(index: cible), hauteur: 300)
        x.toucher("refaire-serie")
        XCTAssertEqual(e.at, cible)
        x.fermer()
        x = try ecran(CoachView())
        x.toucher("reps-5")
        XCTAssertEqual(e.step?.reps, 5)
    }

    /// Calendrier : ‹ et › changent la période affichée
    func testCalendrierPrecedentSuivant() throws {
        final class Boite { var date = Date() }
        let b = Boite(), depart = b.date
        let x = try ecran(CalendarCard(view: .constant(2), anchor: Binding(get: { b.date }, set: { b.date = $0 })))
        x.toucher("cal-prec")
        XCTAssertLessThan(b.date, depart)
        let avant = b.date
        x.toucher("cal-suiv")
        XCTAssertGreaterThan(b.date, avant)
    }
}
