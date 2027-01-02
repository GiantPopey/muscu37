import SwiftUI
import XCTest
@testable import Muscu37

/// Calories dans Santé : estimation du vélo, séances passées, écrans d'accès coupé
extension ImagesTests {
    func testCaloriesDuVelo() throws {
        XCTAssertEqual(Sante.kcalVelo(fractionne: true, minutes: 20, kg: 90), 133, "6 min à 8,8 MET et 14 min à 4, moins le repos")
        XCTAssertEqual(Sante.kcalVelo(fractionne: false, minutes: 20, kg: 90), 90)
        XCTAssertNil(Sante.kcalVelo(fractionne: false, minutes: 20, kg: nil), "sans pesée : pas de chiffre inventé")
        XCTAssertNil(Sante.kcalVelo(fractionne: false, minutes: 0, kg: 90))
    }

    func testCaloriesManquantes() {
        let t = Date()
        var velo = Entry(ex: "velo", fmt: "cardioF", kg: 0, ok: true, step: 1, res: "ok")
        var l = LogItem(id: "c", date: "2026-12-27", day: "jeu", week: "B", entries: [Entry(ex: "rowing", fmt: "37", kg: 40, ok: true, step: 0, res: "ok"), velo])
        XCTAssertEqual(Sante.kcalManquantes(l, velo: true, debut: t, fin: t.addingTimeInterval(1200), pauses: 0, kg: 90), 133)
        velo.kcal = 260
        l.entries[1] = velo
        XCTAssertEqual(Sante.kcalManquantes(l, velo: true, debut: t, fin: t.addingTimeInterval(1200), pauses: 0, kg: 90), 260, "la saisie passe avant l'estimation")
        let plein = Sante.kcalManquantes(l, velo: false, debut: t, fin: t.addingTimeInterval(3600), pauses: 0, kg: 90) ?? 0
        let pause = Sante.kcalManquantes(l, velo: false, debut: t, fin: t.addingTimeInterval(3600), pauses: 1800, kg: 90) ?? 0
        XCTAssertGreaterThan(plein, 0)
        XCTAssertEqual(pause, plein / 2, accuracy: 1, "les pauses ne brûlent rien")
        l.entries.removeAll { $0.ex == "velo" }
        XCTAssertNil(Sante.kcalManquantes(l, velo: true, debut: t, fin: t.addingTimeInterval(1200), pauses: 0, kg: 90))
    }

    /// Cas réel : 94 kcal lues sur le vélo pour 20 min de fractionné
    func testLesCaloriesNoteesServentAuxSuivantes() {
        func velo(_ date: String, _ fmt: String, _ kcal: Int?) -> LogItem {
            var e = Entry(ex: "velo", fmt: fmt, kg: 0, ok: true, step: 5, res: "ok")
            e.kcal = kcal
            return LogItem(id: date, date: date, day: "jeu", week: "B", entries: [e])
        }
        s.data.weights = [Weigh(id: "a", date: "2026-11-06", kg: 90)]
        s.data.logs = [velo("2026-12-20", "cardioF", nil)]
        XCTAssertEqual(s.caloriesVelo(true, 20), 133, "rien de noté : d'après le poids")
        s.data.logs.append(velo("2026-12-27", "cardioF", 94))
        XCTAssertEqual(s.caloriesVelo(true, 20), 94)
        XCTAssertEqual(s.caloriesVelo(true, 10), 47)
        XCTAssertEqual(s.caloriesVelo(false, 20), 90, "l'allure tranquille apprend de son côté")
    }

    func testPoidsLePlusProche() {
        s.data.weights = [Weigh(id: "a", date: "2026-09-08", kg: 80), Weigh(id: "b", date: "2026-11-06", kg: 84)]
        XCTAssertEqual(s.poids(le: "2026-09-20"), 80)
        XCTAssertEqual(s.poids(le: "2026-12-27"), 84)
        s.data.weights = []
        XCTAssertNil(s.poids(le: "2026-12-27"))
    }

    /// Vu le 28/12 : la lecture était posée sur une ligne encore absente et ne partait jamais, donc rien ne s'affichait
    func testLignesCaloriesApparaissentDansLeProfil() throws {
        UserDefaults.standard.set(true, forKey: "sante")
        defer { UserDefaults.standard.removeObject(forKey: "sante") }
        for (acces, texte) in [(Sante.Acces.permis, "Calories à compléter"), (.coupe, "Calories coupées")] {
            let x = try ecran(NavigationStack { SantePage(lecture: { _ in (acces, 2) }) }.environment(\.scenePhase, .active))
            x.jusqua(texte) { x.contient(L(texte)) }
            x.fermer()
        }
        let x = try ecran(NavigationStack { SantePage(lecture: { _ in (.permis, 0) }) }.environment(\.scenePhase, .active))
        x.jusqua("réglage visible") { x.contient(L("Connecter à Santé")) }
        XCTAssertFalse(x.contient(L("Calories à compléter")), "rien à compléter : pas de ligne")
    }

    /// Deux séances inventées : la pause coupée en deux par Santé, puis le vélo compté dans la musculation
    private func aCorriger() -> [CorrectionSante] {
        s.data.logs = [LogItem(id: "deux", date: "2026-10-04", day: "jeu", week: "A", entries: []), LogItem(id: "un", date: "2026-09-27", day: "lun", week: "A", entries: [])]
        func c(_ id: String, _ kcal: Double, _ avant: Double, _ min: Double, _ minAvant: Double) -> CorrectionSante {
            CorrectionSante(id: UUID(), mesures: [], logId: id, moments: [DateInterval(start: jeudi, duration: min * 60)], kcal: kcal, kcalAvant: avant, dureeAvant: minAvant * 60, velo: true)
        }
        return [c("deux", 540, 450, 80, 80), c("un", 560, 700, 80, 100)]
    }

    func testPageSanteACorriger() throws {
        let u = UserDefaults.standard
        u.set(true, forKey: "sante")
        defer { u.removeObject(forKey: "sante") }
        let liste = aCorriger()
        let x = try fige(NavigationStack { SantePage(lecture: { _ in (.permis, 0) }, corrections: { _ in liste }) }.environment(\.scenePhase, .active))
        x.jusqua("la carte") { x.element("sante-a-corriger") != nil }
        verifier(x, "sante-a-corriger")
        x.toucher("sante-a-corriger")
        x.jusqua("la liste s'ouvre") { x.element("sante-corriger-un") != nil }
    }

    /// Une séance à la fois ; ce qui rate le dit et ne bloque pas l'autre
    func testCorrigerUneSeance() throws {
        let liste = aCorriger()
        var demandes: [String] = []
        var x = try fige(CorrigerSante(seances: liste) { demandes.append($0.logId); return $0.logId == "deux" ? .corrigee : .intacte })
        verifier(x, "sante-corriger")
        x.toucher("sante-corriger-deux")
        x.jusqua("corrigée") { x.element("sante-corrigee-deux") != nil }
        XCTAssertNil(x.element("sante-corriger-deux"))
        x.attendre(0.6)
        verifier(x, "sante-corriger-apres")
        x.toucher("sante-corriger-un")
        x.jusqua("rien n'a changé, dit en clair") { x.contient(L("Rien n'a changé dans Santé. Réessaie plus tard.")) }
        XCTAssertEqual(demandes, ["deux", "un"])
        XCTAssertNotNil(x.element("sante-corriger-un"), "on peut réessayer")
        x.fermer()
        x = try fige(CorrigerSante(seances: liste) { _ in .intacte }.frame(width: 320), hauteur: 667)
        verifier(x, "sante-corriger-petit")
    }

    func testEcransCalories() throws {
        verifier(try fige(CaloriesCoupees()), "calories-coupees")
        verifier(try fige(List {
            Section { LignesCalories(acces: .coupe, manquantes: 0) }
            Section { LignesCalories(acces: .permis, manquantes: 12) }
            Section { CardioFields(data: .constant(CardioTest()), fractionne: true, last: nil, estimation: 200) }.listRowInsets(EdgeInsets())
        }), "calories-lignes")
    }
}

private struct CardioTest: CardioData {
    var kcal: Int?
    var resist: [Int]?
    var mins: Int?
    var km: Double?
}
