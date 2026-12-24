import XCTest
@testable import Muscu37
import HealthKit
import UIKit
@testable import Muscu37

/// Fuzzing : tout ce qu'un utilisateur peut coller ou taper, volontairement ou non.
/// Graine fixe (reproductible), 400 essais : quelques secondes seulement.
final class SaisiesHostilesTests: XCTestCase {
    struct Graine: RandomNumberGenerator {
        var s: UInt64
        mutating func next() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
    }
    static let pieges = ["", " ", "\u{0}", "\n\t\r", "%@ %lld %n %s %%", "\\", "\"", "'", "<script>alert(1)</script>", "<img src=x onerror=alert(1)>",
                         "${7*7}", "'; DROP TABLE logs;--", "\u{202E}gnp.exe", "\u{2066}a\u{2069}", "\u{200B}\u{200D}\u{FEFF}", "👨‍👩‍👧‍👦", "🏋🏽‍♀️", "🇧🇪",
                         "e\u{301}\u{301}\u{301}", "ﷺ", "مرحبا", "日本語", "Z̴̡̛͓a̷l̸g̵o", "\u{FFFD}", "\u{10FFFF}", String(repeating: "A", count: 5000),
                         String(repeating: "💪", count: 41), "NaN", "-0", "1e309", "null", "{}", "[]"]
    private func fresh() -> Store { let s = Store(); s.data = DataFile(); return s }
    private func hostile(_ g: inout Graine) -> String {
        (0..<Int.random(in: 1...4, using: &g)).map { _ in
            Bool.random(using: &g) ? Self.pieges.randomElement(using: &g)!
                : String((0..<Int.random(in: 0...12, using: &g)).map { _ in Character(Unicode.Scalar(UInt32.random(in: 1...0x2FFF, using: &g)) ?? Unicode.Scalar(UInt8(63))) })
        }.joined()
    }
    private func sain(_ t: String, _ max: Int) -> Bool {
        t.count <= max && t == t.trimmingCharacters(in: .whitespacesAndNewlines)
            && !t.unicodeScalars.contains { $0.value < 0x20 || (0x202A...0x202E).contains($0.value) || (0x2066...0x2069).contains($0.value) }
    }

    func testNomsSaisisToujoursPropres() {
        var g = Graine(s: 37)
        let s = fresh()
        for _ in 0..<400 {
            let n = hostile(&g)
            let clean = Store.cleanText(n, max: 30)
            XCTAssertTrue(sain(clean, 30), "prénom mal nettoyé : \(n.debugDescription)")
            if let id = s.addCustom(n) { XCTAssertTrue(sain(s.data.customEx[id] ?? "", 40) && !(s.data.customEx[id] ?? "").isEmpty) }
            if s.data.customEx.count >= 190 { s.data.customEx = [:] }
        }
        XCTAssertEqual(Store.cleanText(String(repeating: "💪", count: 41), max: 40).count, 40)
        XCTAssertEqual(Store.cleanText("\u{202E}abc\u{0}"), "abc")
    }

    func testImportNePlanteJamais() {
        var g = Graine(s: 7)
        let base = #"{"v":2,"logs":[{"id":"x","date":"2026-12-07","day":"lun","week":"A","entries":[{"ex":"squat","fmt":"4×5","kg":80,"ok":true,"why":"W"}]}],"weights":[{"id":"2026-12-07","date":"2026-12-07","kg":95.2}],"customEx":{"c_1":"N"},"absences":[{"id":"a","start":"2026-12-01","end":"2026-12-03","kind":"vacances"}]}"#
        for i in 0..<400 {
            let s = fresh()
            let txt: String
            switch i % 3 {
            case 0: txt = hostile(&g)                                    // n'importe quoi
            case 1:                                                      // fichier valide abîmé au hasard
                var c = Array(base)
                for _ in 0..<Int.random(in: 1...6, using: &g) {
                    let k = Int.random(in: 0..<c.count, using: &g)
                    if Bool.random(using: &g) { c.remove(at: k) } else { c.insert(Self.pieges.randomElement(using: &g)!.first ?? Character("x"), at: k) }
                }
                txt = String(c)
            default:                                                     // fichier valide, champs texte piégés
                let p = { (x: String) in String(data: try! JSONEncoder().encode(x), encoding: .utf8)! }
                txt = base.replacingOccurrences(of: #""W""#, with: p(hostile(&g))).replacingOccurrences(of: #""N""#, with: p(hostile(&g)))
                    .replacingOccurrences(of: "80", with: ["1e309", "-5", "500.04", "0", "\"80\"", "null"].randomElement(using: &g)!)
            }
            _ = s.importJSON(txt)
            for (k, v) in s.data.customEx { XCTAssertTrue(k.hasPrefix("c_") && sain(v, 40) && !v.isEmpty) }
            for l in s.data.logs { for e in l.entries { XCTAssertTrue((0.0...500.0).contains(e.kg)); if let w = e.why { XCTAssertTrue(sain(w, 40)) } } }
            XCTAssertTrue(s.data.weights.allSatisfy { $0.kg > 20 && $0.kg < 300 })
        }
    }

    func testAllerRetourAvecEmojisEtAccents() {
        let s = fresh()
        let noms = ["Développé 🏋🏽‍♀️", "مرحبا", "日本語の練習", "Tirage \"serré\" <prise>", String(repeating: "💪", count: 40)]
        for n in noms { XCTAssertNotNil(s.addCustom(n), n) }
        let t = fresh()
        XCTAssertNotNil(t.importJSON(s.exportJSON()))
        XCTAssertEqual(Set(t.data.customEx.values), Set(noms))
    }
}

final class RangsDeTestTests: XCTestCase {
    /// Les données du test de fluidité « tous débloqués » atteignent bien le dernier rang
    func testSeancesDeTestAtteignentLeRang10() {
        XCTAssertEqual(Rewards.compute(Store.seancesDeTest(jours: 1150)).rank, 10)
    }

    /// Suppression d'une séance : l'entraînement de Santé est retrouvé même s'il commence ou finit
    /// quelques secondes à côté de la séance (entraînement en direct), jamais une autre séance du jour
    func testEntrainementSanteRetrouvePourLaSeance() {
        let d = Date(timeIntervalSince1970: 1_800_000_000)
        let s = d, e = d.addingTimeInterval(3600)
        XCTAssertTrue(Sante.chevauche(s.addingTimeInterval(-40), e.addingTimeInterval(25), s, e), "entraînement en direct décalé de quelques secondes")
        XCTAssertTrue(Sante.chevauche(s.addingTimeInterval(90), e.addingTimeInterval(-60), s, e))
        XCTAssertFalse(Sante.chevauche(e.addingTimeInterval(3 * 3600), e.addingTimeInterval(4 * 3600), s, e), "séance du soir : intacte")
        XCTAssertFalse(Sante.chevauche(s.addingTimeInterval(-2 * 3600), s.addingTimeInterval(-3 * 60), s, e), "séance du matin : intacte")
    }


    /// Santé : la musculation ne compte pas le temps du vélo (vélo au début ou à la fin retranché, au milieu en pause)
    func testMusculationSansLeVelo() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000), m = 60.0
        let fin = Sante.strengthSpan(start: t0, end: t0 + 112 * m, bikes: [DateInterval(start: t0 + 92 * m, end: t0 + 112 * m)])
        XCTAssertEqual(fin.end.timeIntervalSince(fin.start), 92 * m)
        XCTAssertTrue(fin.pauses.isEmpty)
        let debut = Sante.strengthSpan(start: t0, end: t0 + 100 * m, bikes: [DateInterval(start: t0 + 1 * m, end: t0 + 21 * m)])
        XCTAssertEqual(debut.start, t0 + 21 * m)
        let milieu = Sante.strengthSpan(start: t0, end: t0 + 100 * m, bikes: [DateInterval(start: t0 + 40 * m, end: t0 + 60 * m)])
        XCTAssertEqual(milieu.start, t0); XCTAssertEqual(milieu.end, t0 + 100 * m)
        XCTAssertEqual(milieu.pauses, [DateInterval(start: t0 + 40 * m, end: t0 + 60 * m)])
        XCTAssertEqual(Sante.pauseEvents(milieu.pauses).count, 2)
        let rien = Sante.strengthSpan(start: t0, end: t0 + 60 * m, bikes: [])
        XCTAssertEqual(rien.end, t0 + 60 * m)
    }

    /// Séries automatiques : tempo de l'exercice, sinon de tous, sinon 4 s ; +5 % par série ; échantillons bornés et limités à 30
    func testTempoAppris() {
        var e: [String: [Double]] = [:]
        XCTAssertEqual(Tempo.secondes("curlBarre", e, ajuste: 0), 4)
        Tempo.noter("curlBarre", secondes: 9, reps: 3, dans: &e)                     // 3 s/rép.
        XCTAssertEqual(Tempo.secondes("curlBarre", e, ajuste: 0), 3, accuracy: 0.001)
        XCTAssertEqual(Tempo.secondes("poulPecs", e, ajuste: 0), 3, accuracy: 0.001, "exercice nouveau : tempo du haut du corps")
        Tempo.noter("squat", secondes: 15, reps: 3, dans: &e)                        // 5 s/rép. au bas du corps
        XCTAssertEqual(Tempo.secondes("legExt", e, ajuste: 0), 5, accuracy: 0.001, "exercice nouveau du bas : tempo du bas")
        XCTAssertEqual(Tempo.secondes("poulPecs", e, ajuste: 0), 3, accuracy: 0.001, "le bas ne compte pas pour le haut")
        XCTAssertEqual(Tempo.secondes("releves", e, ajuste: 0), 4, accuracy: 0.001, "abdos sans série : tempo de tous")
        e["squat"] = nil
        XCTAssertEqual(Tempo.secondes("curlBarre", e, ajuste: 0.5), 3.5, accuracy: 0.001)
        XCTAssertEqual(Tempo.duree("curlBarre", reps: 5, e, ajuste: 0), 5 * 3 * 1.05 * 1.05, accuracy: 0.001)
        Tempo.noter("curlBarre", secondes: 2, reps: 7, dans: &e)                     // trop rapide : écarté
        Tempo.noter("curlBarre", secondes: 300, reps: 3, dans: &e)                   // téléphone oublié : écarté
        XCTAssertEqual(e["curlBarre"]?.count, 1)
        for _ in 0..<40 { Tempo.noter("curlBarre", secondes: 12, reps: 3, dans: &e) }
        XCTAssertEqual(e["curlBarre"]?.count, 30)
        XCTAssertEqual(Tempo.secondes("curlBarre", e, ajuste: 0), 4, accuracy: 0.001)
        XCTAssertEqual(Tempo.secondes("curlBarre", e, ajuste: 9), 8, "borné à 8 s")
    }

    /// Tempo appris : copié dans l'export et les copies, nettoyé à la lecture, repris à l'import sans écraser ce qui est appris
    func testTempoSauvegarde() {
        let avant = Tempo.echantillons()
        defer { Tempo.remplacer(avant) }
        XCTAssertEqual(Tempo.nettoyer(["squat": [3, 50, 0.1], "x y": [3], "legExt": [99]]), ["squat": [3]])
        Tempo.remplacer(["squat": [3]])
        let s = Store(); s.data = DataFile()
        XCTAssertTrue(s.exportJSON().contains("\"tempo\""))
        Tempo.remplacer(["squat": [5]])
        _ = s.importJSON(#"{"v":2,"tempo":{"squat":[3],"legExt":[4]}}"#)
        XCTAssertEqual(Tempo.echantillons(), ["squat": [5], "legExt": [4]], "l'exercice déjà appris garde son tempo")
        var f = DataFile(); f.tempo = ["legCurl": [6]]
        let copie = try! JSONDecoder().decode(DataFile.self, from: JSONEncoder().encode(f))
        s.restore(copie)
        XCTAssertEqual(Tempo.echantillons(), ["legCurl": [6]], "restauration : le tempo de la copie")
        XCTAssertNil(s.data.tempo, "le fichier de l'app ne le garde pas")
        Tempo.reinitialiser()
        XCTAssertEqual(Tempo.echantillons(), [:])
    }

    /// Retirer / ajouter un exercice pour aujourd'hui seulement ou dans le programme
    func testEditionAujourdhuiOuProgramme() {
        let d = "2026-12-21", demain = "2026-12-22"
        let b = Block(kind: .k37, ex: ["poulPecs", "curlBarre"]), c = Block(kind: .k37, ex: ["legExt"])
        var plan = [b, c]
        let jour = { (date: String) in Day(id: "x", name: "", short: "", title: "", upper: true, plan: plan).blocks("A", on: date).map(\.ex) }
        Edition.retirer("poulPecs", de: b.id, &plan, jour: d)
        XCTAssertEqual(jour(d), [["curlBarre"], ["legExt"]], "aujourd'hui : l'écarté n'y est plus, à la même place")
        XCTAssertEqual(jour(demain), [["poulPecs", "curlBarre"], ["legExt"]], "demain : le programme est intact")
        let v = plan.first { $0.base == b.id }!
        XCTAssertEqual(Edition.retires(v, plan), ["poulPecs"])
        Edition.ajouter("shrugs", a: v.id, &plan, jour: d)
        XCTAssertEqual(jour(d).first, ["curlBarre", "shrugs"], "une 2e modification du jour touche la même version")
        let v2 = plan.first { $0.id == v.id }!
        XCTAssertTrue(Edition.duJourSeulement("shrugs", v2, plan), "ajouté aujourd'hui : seulement « aujourd'hui » pour le retirer")
        XCTAssertFalse(Edition.duJourSeulement("curlBarre", v2, plan), "exercice du programme : les deux propositions")
        XCTAssertFalse(Edition.duJourSeulement("curlBarre", b, plan))
        Edition.remettre(v.id, &plan)
        XCTAssertEqual(jour(d), jour(demain), "remettre : l'étape redevient celle du programme")
        XCTAssertEqual(plan.count, 2)
        Edition.retirer("legExt", de: c.id, &plan, jour: d)
        plan = Edition.nettoyer(plan, avant: d)
        XCTAssertEqual(jour(d), [["poulPecs", "curlBarre"]], "dernier exercice retiré aujourd'hui : l'étape disparaît ce jour-là")
        XCTAssertEqual(jour(demain).count, 2)
        plan = Edition.nettoyer(plan, avant: demain)
        XCTAssertEqual(plan.count, 2, "le lendemain, la version du jour passée est retirée")
        XCTAssertNil(plan[1].sauf)
        Edition.retirer("poulPecs", de: b.id, &plan, jour: nil)
        Edition.ajouter("shrugs", a: b.id, &plan, jour: nil)
        XCTAssertEqual(jour(demain).first, ["curlBarre", "shrugs"], "dans le programme")
        Edition.retirer("curlBarre", de: b.id, &plan, jour: nil); Edition.retirer("shrugs", de: b.id, &plan, jour: nil)
        XCTAssertEqual(Edition.nettoyer(plan, avant: d).count, 1, "étape vidée dans le programme : supprimée")
    }

    /// Réglages : lus, nettoyés (clés connues, valeurs plausibles), réappliqués ; JSON aller-retour
    func testReglagesCopie() {
        let u = UserDefaults(suiteName: "test-reglages")!
        u.removePersistentDomain(forName: "test-reglages")
        u.set(false, forKey: "sound"); u.set(3, forKey: "relDays"); u.set("doux", forKey: "relTone"); u.set(true, forKey: "sante")
        let r = Reglages.lire(u)
        XCTAssertEqual(r["sound"], .b(false)); XCTAssertEqual(r["relDays"], .n(3)); XCTAssertEqual(r["relTone"], .s("doux"))
        XCTAssertNil(r["sante"], "Santé se reconnecte sur chaque téléphone")
        let json = try! JSONEncoder().encode(r)
        XCTAssertEqual(try! JSONDecoder().decode([String: Reglages.Valeur].self, from: json), r)
        XCTAssertEqual(Reglages.nettoyer(["x": .b(true), "idleMin": .n(.infinity), "relTone": .s(String(repeating: "a", count: 80))]), [:])
        let v = UserDefaults(suiteName: "test-reglages-2")!
        v.removePersistentDomain(forName: "test-reglages-2")
        Reglages.appliquer(r, v)
        XCTAssertEqual(v.object(forKey: "sound") as? Bool, false); XCTAssertEqual(v.object(forKey: "relDays") as? Double, 3)
        Reglages.effacer(v)
        XCTAssertNil(v.object(forKey: "sound"))
    }

    /// Tempo d'un seul exercice : les autres gardent le leur ; il repart du tempo de sa partie du corps
    func testTempoUnExercice() {
        let avant = Tempo.echantillons()
        defer { Tempo.remplacer(avant) }
        Tempo.remplacer(["poulPecs": [3], "curlBarre": [5], "legExt": [4]])
        XCTAssertEqual(Tempo.depart("poulPecs"), 5, accuracy: 0.001, "sans ses séries : le tempo du haut (curl)")
        Tempo.reinitialiser("poulPecs")
        XCTAssertEqual(Tempo.echantillons(), ["curlBarre": [5], "legExt": [4]])
    }

    /// Les séries 3/7 portent leur nombre de répétitions ; les autres formats non
    func testSeriesAvecRepetitions() {
        let b = Block(kind: .k37, ex: ["poulPecs", "curlBarre"])
        let w = P.steps(b, fmt: "37").filter(\.work)
        XCTAssertEqual(w.prefix(5).compactMap(\.reps), [3, 4, 5, 6, 7])
        XCTAssertTrue(P.steps(Block(kind: .classic, ex: ["poulPecs"]), fmt: "cl").allSatisfy { $0.reps == nil })
    }

    /// Calories estimées pour Santé (sans montre) : MET selon le format, sans le vélo
    func testCaloriesEstimees() {
        XCTAssertEqual(Sante.kcalEstimees(fmts: ["37"], kg: 80, secondes: 3600), (5.8 - 1) * 80)
        XCTAssertEqual(Sante.kcalEstimees(fmts: ["cl", "cardio"], kg: 80, secondes: 1800), ((3.5 - 1) * 80 / 2).rounded())
        XCTAssertNil(Sante.kcalEstimees(fmts: ["37"], kg: nil, secondes: 3600), "sans pesée, pas d'estimation")
        XCTAssertNil(Sante.kcalEstimees(fmts: ["cardio"], kg: 80, secondes: 3600))
    }
}
