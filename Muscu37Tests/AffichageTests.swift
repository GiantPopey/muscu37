import XCTest
@testable import Muscu37
import HealthKit
import UIKit
@testable import Muscu37

final class CatchUpTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func testDeclaredStepGivesStepXPOnlyNoRecordNoPerfect() {
        let l1 = LogItem(id: "2027-01-01-lun", date: "2027-01-01", day: "lun", week: "A",
                         entries: [Entry(ex: "rowing", fmt: "37", kg: 25, ok: true, step: 0, res: "ok")])
        let l2 = LogItem(id: "2027-01-08-lun", date: "2027-01-08", day: "lun", week: "A",
                         entries: [Entry(ex: "rowing", fmt: "37", kg: 40, ok: true, step: 0, res: "ok", decl: true)])
        let p = Rewards.compute([l1, l2])
        XCTAssertEqual(p.xp, 40 + 20)
        XCTAssertEqual(p.records, 0)
        XCTAssertEqual(p.perfect, 1)
    }

    func testAtMostTwoRewardedSessionsPer24Hours() {
        func log(_ id: String, _ h: Double) -> LogItem {
            var l = LogItem(id: id, date: "2027-01-01", day: id, week: "A",
                            entries: [Entry(ex: "rowing", fmt: "37", kg: 25, ok: true, step: 0, res: "ok")])
            l.start = t0.addingTimeInterval(h * 3600)
            return l
        }
        // Deux séances la même nuit : les deux comptent ; une troisième dans les 24 h ne rapporte rien
        XCTAssertEqual(Rewards.compute([log("a", 0), log("b", 3)], prevues: { _ in 1 }).xp, 80)
        XCTAssertEqual(Rewards.compute([log("a", 0), log("b", 3), log("c", 20)], prevues: { _ in 1 }).xp, 80, "la 3e ne compte pas non plus pour le bonus")
        // Plus de 24 h après la première : de nouveau récompensée, et 3e séance de la semaine (+100 XP)
        XCTAssertEqual(Rewards.compute([log("a", 0), log("b", 3), log("c", 25)], prevues: { _ in 1 }).xp, 120 + Series.bonus3)
    }

    func testDeclaredStepsMustFitTimeAway() {
        XCTAssertTrue(Store.declarable(planned: [600, 600], away: 600))
        XCTAssertFalse(Store.declarable(planned: [600, 600, 600], away: 600))
        XCTAssertTrue(Store.declarable(planned: [], away: 0))
    }

    func testSessionClosesSixHoursAfterItStarted() {
        var d = Draft()
        d.started = t0
        XCTAssertTrue(d.isOpen(t0.addingTimeInterval(5 * 3600)), "Ouverte la même nuit, même après minuit")
        XCTAssertFalse(d.isOpen(t0.addingTimeInterval(6 * 3600 + 60)), "Jamais plus de 6 h")
        // Même avec une action récente : le délai part du début de la séance
        d.times = [TimeMark(b: 0, x: "rowing", l: "3", w: true, warm: false, s: t0.addingTimeInterval(5.5 * 3600), e: nil)]
        XCTAssertFalse(d.isOpen(t0.addingTimeInterval(6.5 * 3600)))
        XCTAssertFalse(Draft().isOpen(t0))
    }
}

final class RenouvellementTests: XCTestCase {
    func testReadsExpirationFromSignedProfile() {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict><key>ExpirationDate</key><date>2027-01-05T10:00:00Z</date></dict></plist>
        """
        // Le vrai profil entoure le XML de données binaires de signature
        let data = Data([0x30, 0x82, 0x01]) + Data(xml.utf8) + Data([0x00, 0xA0])
        XCTAssertEqual(Renouvellement.parse(data), ISO8601DateFormatter().date(from: "2027-01-05T10:00:00Z"))
        XCTAssertNil(Renouvellement.parse(Data("pas un profil".utf8)))
    }

    func testLevel100TakesAboutFourYearsAtMaxPace() {
        let total = Rewards.xpAt(level: 100)
        XCTAssertEqual(total, 202_856)
        // Au rythme maximal (1000 XP par semaine, bonus compris) : environ 4 ans
        let weeks = Double(total) / Double(Series.plafondSemaine)
        XCTAssertTrue((195.0...210.0).contains(weeks), "\(weeks) semaines")
    }
}

/// Animations d'exercices : mêmes contrôles que scripts/animations/engine.py, rejoués sur le code livré.
final class AnimTests: XCTestCase {
    private let segs: [(String, String, String)] = [("ankle", "knee", "shin"), ("knee", "hip", "thigh"), ("hip", "sh", "torso"), ("sh", "elbow", "up"),
                                                   ("elbow", "hand", "fore"), ("knee2", "hip", "thigh"), ("ankle2", "knee2", "shin"), ("toe", "ankle", "foot"), ("hand", "handEnd", "palm")]
    private let hiFor: [String: Set<String>] = ["dorsaux": ["torsoBack"], "pec_mil": ["torsoFront", "chest"], "pec_haut": ["torsoFront", "chest"], "traps": ["traps", "torsoBack"],
                                                "biceps": ["upper"], "triceps": ["upper"], "abdos": ["abs"], "quad": ["thigh"], "ischios": ["thigh"], "fess_max": ["glute"],
                                                "mollets": ["shin"], "lombaires": ["torsoBack"], "delt_ant": ["shoulder"], "delt_lat": ["shoulder"],
                                                "delt_post": ["shoulderBack", "shoulder"], "avantbras": ["fore"],
                                                "tibial": ["shin"], "adducteurs": ["thigh"], "obliques": ["abs"], "fess_moy": ["glute", "thigh"]]

    private func frames(_ s: AnimSpec) -> [[String: CGPoint]] {
        (0..<210).map { AnimEngine.joints(s, AnimEngine.k(s, Double($0) / 60)) }
    }

    func testEveryExerciseHasAnAnimation() {
        for ex in P.names.keys { XCTAssertTrue(ExerciseAnimation.available(ex), "\(ex) sans animation") }
    }

    func testHighlightMatchesMainMuscle() {
        for (ex, s) in AnimSpec.all {
            if Anatomy.cardio([ex]) { XCTAssertEqual(s.hi, ["heart"], "\(ex) : le cardio colore le cœur, pas les jambes"); continue }
            let want = (Anatomy.map[ex]?.0 ?? []).reduce(into: Set<String>()) { $0.formUnion(hiFor[$1] ?? []) }
            XCTAssertFalse(want.isDisjoint(with: s.hi), "\(ex) : la partie colorée ne correspond pas au muscle principal")
        }
    }

    func testMovementsAreCoherent() {
        let L = AnimEngine.len, g = AnimEngine.g
        for (ex, s) in AnimSpec.all {
            let F = frames(s)
            let front = s.view == .front
            // Longueurs constantes (pas de membre qui s'étire)
            for (a, b, n) in segs where F[0][a] != nil && F[0][b] != nil {
                if front && n == "fore" && s.foreScale != 1 { continue }
                // Buste qui tourne face à nous : la carrure se rétrécit, le segment du buste aussi
                if front && n == "torso" && s.a["rot"] != nil { continue }
                // Bras tendus vers l'avant, vus de face : raccourcis par la perspective
                if front && (n == "up" || n == "fore") && s.armIK != nil { continue }
                if n == "torso" && s.a["lift"] != nil { continue }
                let ls = F.map { AnimEngine.dist($0[a]!, $0[b]!) }
                XCTAssertLessThan(ls.max()! - ls.min()!, 0.5, "\(ex) : \(n) change de longueur")
                if !front { XCTAssertEqual(ls[0], L[n]!, accuracy: 0.5, "\(ex) : \(n) mal dimensionné") }
            }
            for f in F {
                for (j, p) in f {
                    let r: CGFloat = j == "head" ? 13 : 4
                    XCTAssertLessThanOrEqual(p.y + r, g + 2, "\(ex) : \(j) passe sous le sol")
                    XCTAssertGreaterThanOrEqual(p.y - r, -AnimEngine.top, "\(ex) : \(j) sort du cadre")
                }
                // Genou jamais en hyperextension ; coude jamais plié à l'envers (mouvements dans le plan du profil)
                if !front, let hip = f["hip"], let knee = f["knee"], let ank = f["ankle"] {
                    XCTAssertGreaterThanOrEqual(AnimEngine.cross(AnimEngine.sub(knee, hip), AnimEngine.sub(ank, knee)), -0.02 * L["thigh"]! * L["shin"]!, "\(ex) : genou à l'envers")
                }
                if !front && s.arm == "sagittal", let sh = f["sh"], let el = f["elbow"], let h = f["hand"] {
                    XCTAssertLessThanOrEqual(AnimEngine.cross(AnimEngine.sub(el, sh), AnimEngine.sub(h, el)), 0.05 * L["up"]! * L["fore"]!, "\(ex) : coude à l'envers")
                }
            }
            // Appuis fixes
            for j in s.fixed {
                let xs = F.map { $0[j]!.x }, ys = F.map { $0[j]!.y }
                XCTAssertLessThan(max(xs.max()! - xs.min()!, ys.max()! - ys.min()!), 0.6, "\(ex) : l'appui \(j) bouge")
            }
            // Fluidité : pas de saut, accélérations douces (départs et arrêts progressifs, pas un mouvement linéaire mécanique)
            for j in F[0].keys {
                let v = (1..<F.count).map { AnimEngine.dist(F[$0][j]!, F[$0 - 1][j]!) }
                XCTAssertLessThan(v.max()!, 3.5, "\(ex) : \(j) trop rapide")
                XCTAssertLessThan((1..<v.count).map { abs(v[$0] - v[$0 - 1]) }.max()!, 0.25, "\(ex) : à-coup sur \(j)")
            }
            // Machines : trajectoire droite imposée par le rail
            if let j = s.rail {
                let p0 = F[0][j]!, p1 = F.max { AnimEngine.dist($0[j]!, p0) < AnimEngine.dist($1[j]!, p0) }![j]!
                let d = max(AnimEngine.dist(p0, p1), 1)
                let dev = F.map { abs(AnimEngine.cross(AnimEngine.sub(p1, p0), AnimEngine.sub($0[j]!, p0))) / d }.max()!
                XCTAssertLessThan(dev, 1, "\(ex) : \(j) quitte son rail")
            }
            // Presse : rail dans l'axe de la hanche, pied à plat sur le plateau, plateau sur sa glissière
            if let j = s.rail, let through = s.railThrough {
                let p0 = F[0][j]!, p1 = F.max { AnimEngine.dist($0[j]!, p0) < AnimEngine.dist($1[j]!, p0) }![j]!
                let q = F[0][through]!
                XCTAssertLessThan(abs(AnimEngine.cross(AnimEngine.sub(p1, p0), AnimEngine.sub(q, p0))) / max(AnimEngine.dist(p0, p1), 1), 3, "\(ex) : rail décalé")
            }
            if let pa = s.plate {
                let u = AnimEngine.pol(.zero, 1, pa), v = CGPoint(x: -u.y, y: u.x)
                var track: (CGPoint, CGPoint)?
                for p in s.props { if case let .line(a, b, _, c) = p, c == 0xB5B5BC { track = (a, b) } }
                XCTAssertNotNil(track, "\(ex) : glissière absente")
                for f in F {
                    let c = f["plateC"]!, a = f["ankle"]!, t = f["toe"]!
                    let heel = CGPoint(x: c.x - u.x * 7, y: c.y - u.y * 7), mid = CGPoint(x: (a.x + t.x) / 2, y: (a.y + t.y) / 2)
                    XCTAssertLessThan(AnimEngine.dist(heel, mid), 0.5, "\(ex) : pied décollé du plateau")
                    if let (t0, t1) = track {
                        let low = CGPoint(x: c.x + v.x * 24, y: c.y + v.y * 24)
                        XCTAssertLessThan(abs(AnimEngine.cross(AnimEngine.sub(t1, t0), AnimEngine.sub(low, t0))) / AnimEngine.dist(t0, t1), 3, "\(ex) : plateau hors glissière")
                    }
                }
            }
            if let j = s.vertical {
                let xs = F.map { $0[j]!.x }
                XCTAssertLessThan(xs.max()! - xs.min()!, 14, "\(ex) : barre pas verticale")
            }
            let amp = F.flatMap { f in f.keys.map { AnimEngine.dist(F[0][$0]!, f[$0]!) } }.max()!
            XCTAssertGreaterThanOrEqual(amp, CGFloat(s.minAmp), "\(ex) : mouvement trop petit")
        }
    }
}

final class MissingKgTests: XCTestCase {
    func testCoachAsksForAMissingLoad() {
        let s = Store()
        s.data = DataFile()
        // Séance construite pour le test (indépendante du programme de départ)
        let day = Day(id: "lun", name: "Lundi", short: "Lun", title: "Haut A", upper: true, plan: [
            Block(kind: .classic, ex: ["shrugs", "machAbdos"], sets: 3, reps: "12", rest: 60, sw: 15),
            Block(kind: .classic, ex: ["releves"], sets: 3, reps: "12", rest: 60, sw: 15),
            P.cardio(fractionne: true), P.cardio(fractionne: false)])
        // Étape « shrugs + machine abdos » : pas de charge de départ pour les shrugs
        let i = day.blocks("A").firstIndex { $0.ex.contains("shrugs") }!
        XCTAssertEqual(s.missingKg(day: day, week: "A", block: i).map { $0.split(separator: "|").first.map(String.init) }, ["shrugs"])
        // Relevés de jambes : poids du corps, rien à demander
        let j = day.blocks("A").firstIndex { $0.ex.contains("releves") }!
        XCTAssertTrue(s.missingKg(day: day, week: "A", block: j).isEmpty)
        // Vélo (tranquille ou fractionné) : jamais de charge, même sans historique
        XCTAssertTrue(s.missingKg(day: day, week: "A", block: 2).isEmpty)
        XCTAssertTrue(s.missingKg(day: day, week: "A", block: 3).isEmpty)
        // Une fois la charge notée, plus rien ne manque
        let b = day.blocks("A")[i], f = P.fmt(b, upper: day.upper, week: "A")
        var d = s.draft(day.id, "A"); d.kg["shrugs|" + f] = 30; s.setDraft(d, day.id, "A")
        XCTAssertTrue(s.missingKg(day: day, week: "A", block: i).isEmpty)
    }
}

final class RangsImagesTests: XCTestCase {
    /// Rangs 4 à 10 : relâché → 2 intermédiaires → pose ; rangs 1 à 3 : image seule (effet au toucher)
    func testEachRankHasItsOwnArtAndPoseFrames() {
        XCTAssertEqual(Set(Ranks.list.map(\.image)).count, 10, "chaque rang a son propre personnage")
        for r in Ranks.list {
            let frames = RankArt.frames(r.image)
            XCTAssertEqual(frames.count, r.id >= 4 ? 4 : 1, "rang \(r.id)")
            for n in frames + [r.image + "_near", r.image + "_hint", r.image + "_shadow"] {
                XCTAssertNotNil(UIImage(named: n), n)
            }
            XCTAssertFalse(r.pose.isEmpty)
        }
    }
}

final class ResetTests: XCTestCase {
    /// Réinitialiser efface tout, sauf les pesées venues de Santé
    func testResetKeepsOnlyHealthWeights() {
        let s = Store()
        let saved = s.data
        defer { s.data = saved; s.save() }
        s.data.weights = [Weigh(id: "2026-12-01", date: "2026-12-01", kg: 80, source: "sante"),
                          Weigh(id: "2026-12-02", date: "2026-12-02", kg: 81)]
        s.data.logs = [LogItem(id: "x", date: "2026-12-01", day: "lun", week: "A", entries: [])]
        s.data.profile.name = "Yen"
        s.resetAll()
        XCTAssertEqual(s.data.weights.map(\.kg), [80])
        XCTAssertTrue(s.data.logs.isEmpty)
        XCTAssertEqual(s.data.profile.name, "")
        XCTAssertEqual(s.progression.xp, 0)
    }

    /// On n'efface que ce qui est coché
    func testResetOnlyPickedParts() {
        let s = Store()
        let saved = s.data
        defer { s.data = saved; s.save() }
        s.data.weights = [Weigh(id: "2026-12-02", date: "2026-12-02", kg: 81)]
        s.data.logs = [LogItem(id: "x", date: "2026-12-01", day: "lun", week: "A", entries: [])]
        s.reset([.pesees])
        XCTAssertTrue(s.data.weights.isEmpty)
        XCTAssertEqual(s.data.logs.count, 1, "Les séances ne sont pas cochées : elles restent")
        // Export partiel : seulement les pesées cochées
        let json = s.exportJSON([.seances])
        XCTAssertTrue(json.contains("\"logs\""))
        XCTAssertFalse(json.contains("\"weights\""))
    }
}
