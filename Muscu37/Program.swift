import Foundation

enum Kind { case k37, heavy, classic }

struct Block {
    var kind: Kind
    var ex: [String]
    var sets: Int = 3
    var reps: String = "12"
    var rest: Int = 60
    var sw: Int = 15
}

struct Step: Hashable {
    var work: Bool
    var ex: String
    var label: String
    var secs: Int
}

struct Day: Identifiable {
    let id: String
    let name: String
    let short: String
    let title: String
    let upper: Bool
    let make: (String) -> [Block]
    func blocks(_ week: String) -> [Block] { make(week) }
}

enum P {
    static let names: [String: String] = [
        "devInc": "Développé incliné haltères", "pouHaut": "Poulie haut du dos", "devMach": "Développé machine",
        "rowing": "Rowing haut du dos", "poulPecs": "Poulie pecs", "biceps": "Biceps",
        "elevLat": "Élévation latérale 1 bras", "triceps": "Triceps", "poulAbdos": "Poulie abdos",
        "releves": "Relevés de jambes", "shrugs": "Shrugs", "machAbdos": "Machine abdos", "squat": "Squat",
        "legExt": "Leg extension", "legCurl": "Leg curl", "poulFess": "Poulie fessiers", "mollets": "Mollets",
        "basDos": "Bas du dos", "devEp": "Développé épaules assis", "machEp": "Machine épaules coude plié",
        "facePull": "Face pull", "rdl": "Soulevé de terre roumain", "presse": "Presse à cuisses",
        "hipThrust": "Hip thrust", "avantBras": "Avant-bras"
    ]
    static let defaults: [String: Double] = [
        "devInc": 20, "pouHaut": 45, "devMach": 40, "rowing": 25, "poulPecs": 7.5, "biceps": 20, "elevLat": 8,
        "triceps": 12, "poulAbdos": 12, "machAbdos": 15, "squat": 60, "legExt": 50, "poulFess": 8, "basDos": 25,
        "machEp": 8, "avantBras": 10
    ]
    static let uni: Set<String> = ["elevLat", "poulFess"]
    static let bigSteps: Set<String> = ["squat", "rdl", "presse", "legExt", "legCurl", "hipThrust"]
    static func name(_ x: String) -> String { names[x] ?? x }
    static func step(_ x: String) -> Double { bigSteps.contains(x) ? 5 : 2.5 }

    static let rappels: [String] = [
        "3/7 = séries de 3, 4, 5, 6, 7 répétitions, 15 s de repos, même charge (environ ce que tu ferais 10 à 12 fois).",
        "Super-set 3/7 : cycle complet de A, 30 s, cycle de B, 30 s, 2e cycle de A, 30 s, 2e cycle de B.",
        "Exercice 3/7 seul : 2 min 30 entre les 2 cycles.",
        "Lourd : alterner série par série, 1 min 30 entre chaque, ne pas aller à l'échec.",
        "Sem. A : haut 4×5 / bas 4×8. Sem. B : haut 4×8 / bas 4×5.",
        "2 cycles propres ou toutes les séries réussies : monte la charge la séance suivante.",
        "Finir les 3/7 à 1 ou 2 répétitions de l'échec. Jamais d'échec sur squat et soulevé roumain."
    ]

    static let days: [Day] = [
        Day(id: "lun", name: "Lundi", short: "Lun", title: "Haut A", upper: true, make: { (_: String) -> [Block] in [
            Block(kind: .heavy, ex: ["devInc", "pouHaut"]),
            Block(kind: .k37, ex: ["devMach", "rowing"]),
            Block(kind: .k37, ex: ["poulPecs", "biceps"]),
            Block(kind: .k37, ex: ["elevLat", "triceps"]),
            Block(kind: .classic, ex: ["poulAbdos", "releves"], sets: 3, reps: "12-15", rest: 60, sw: 15),
            Block(kind: .classic, ex: ["shrugs", "machAbdos"], sets: 3, reps: "12", rest: 60, sw: 15)
        ] }),
        Day(id: "mar", name: "Mardi", short: "Mar", title: "Bas A", upper: false, make: { (_: String) -> [Block] in [
            Block(kind: .heavy, ex: ["squat"]),
            Block(kind: .k37, ex: ["legExt", "legCurl"]),
            Block(kind: .k37, ex: ["poulFess"]),
            Block(kind: .k37, ex: ["mollets"]),
            Block(kind: .classic, ex: ["basDos"], sets: 3, reps: "12-15", rest: 90, sw: 15)
        ] }),
        Day(id: "jeu", name: "Jeudi", short: "Jeu", title: "Haut B", upper: true, make: { (_: String) -> [Block] in [
            Block(kind: .k37, ex: ["devMach", "pouHaut"]),
            Block(kind: .heavy, ex: ["devEp", "rowing"]),
            Block(kind: .k37, ex: ["biceps", "triceps"]),
            Block(kind: .k37, ex: ["machEp", "facePull"]),
            Block(kind: .classic, ex: ["machAbdos", "releves"], sets: 3, reps: "12-15", rest: 60, sw: 15)
        ] }),
        Day(id: "sam", name: "Samedi", short: "Sam", title: "Bas B", upper: false, make: { (w: String) -> [Block] in
            let alt: Block = w == "A"
                ? Block(kind: .classic, ex: ["hipThrust"], sets: 3, reps: "8-12", rest: 120, sw: 15)
                : Block(kind: .k37, ex: ["poulFess"])
            return [
                Block(kind: .heavy, ex: ["rdl"]),
                Block(kind: .k37, ex: ["presse"]),
                Block(kind: .k37, ex: ["legCurl", "legExt"]),
                alt,
                Block(kind: .k37, ex: ["mollets"]),
                Block(kind: .k37, ex: ["avantBras"])
            ]
        })
    ]

    static func day(_ id: String) -> Day { days.first { $0.id == id } ?? days[0] }

    static func fmt(_ b: Block, upper: Bool, week: String) -> String {
        switch b.kind {
        case .heavy: return (week == "A") == upper ? "4×5" : "4×8"
        case .k37: return "37"
        case .classic: return "cl"
        }
    }

    static func minutes(_ b: Block) -> Double {
        switch b.kind {
        case .k37:
            if b.ex.count > 1 { return b.ex.contains(where: { uni.contains($0) }) ? 11 : 10.5 }
            return uni.contains(b.ex[0]) ? 7.5 : 7
        case .heavy:
            return b.ex.count > 1 ? 14 : (b.ex[0] == "squat" ? 15 : 14)
        case .classic:
            if b.ex.count > 1 { return b.ex.contains("shrugs") ? 7 : 8 }
            return b.rest >= 120 ? 8 : 5
        }
    }

    static func subtitle(_ b: Block, fmt: String) -> String {
        let m = nf(minutes(b)) + " min"
        switch b.kind {
        case .k37: return "3/7 × 2 cycles · " + (b.ex.count > 1 ? "super-set" : "seul") + " · " + m
        case .heavy: return (b.ex.count > 1 ? "série par série" : "repos 2:30") + " · " + m
        case .classic:
            let r = b.rest >= 120 ? "2:00" : (b.rest >= 90 ? "1:30" : "1:00")
            return "\(b.sets) × \(b.reps) · repos \(r) · " + m
        }
    }

    static func dayMinutes(_ d: Day, week: String) -> Int {
        Int((d.blocks(week).reduce(0.0) { $0 + minutes($1) + 1 } + (d.upper ? 10 : 15)).rounded())
    }

    static func steps(_ b: Block, fmt: String) -> [Step] {
        var s: [Step] = []
        func w(_ x: String, _ l: String) { s.append(Step(work: true, ex: x, label: l, secs: 0)) }
        func r(_ sec: Int, _ l: String) { s.append(Step(work: false, ex: "", label: l, secs: sec)) }
        func cycle(_ x: String) {
            for (i, n) in [3, 4, 5, 6, 7].enumerated() {
                if uni.contains(x) {
                    w(x, "\(n) rép. · côté gauche")
                    w(x, "\(n) rép. · côté droit")
                } else {
                    w(x, "\(n) répétitions")
                    if i < 4 { r(15, "Repos") }
                }
            }
        }
        if b.kind == .k37 {
            if b.ex.count > 1 {
                let a = b.ex[0], c = b.ex[1]
                cycle(a); r(30, "Change de poste"); cycle(c); r(30, "Change de poste")
                cycle(a); r(30, "Change de poste"); cycle(c)
            } else {
                cycle(b.ex[0]); r(150, "Repos entre les cycles"); cycle(b.ex[0])
            }
            return s
        }
        let heavy = b.kind == .heavy
        let n = heavy ? 4 : b.sets
        let reps = heavy ? String(fmt.split(separator: "×").last ?? "") : b.reps
        let rest = heavy ? (b.ex.count > 1 ? 90 : 150) : b.rest
        for i in 1...n {
            let lab = "Série \(i)/\(n) · \(reps) rép."
            if b.ex.count > 1 {
                w(b.ex[0], lab)
                r(heavy ? 90 : b.sw, heavy ? "Repos" : "Change de poste")
                w(b.ex[1], lab)
                if i < n { r(rest, "Repos") }
            } else {
                w(b.ex[0], lab)
                if i < n { r(rest, "Repos") }
            }
        }
        return s
    }
}

func nf(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...1))) }
func mmss(_ t: TimeInterval) -> String {
    let s = max(0, Int(t.rounded(.up)))
    let r = s % 60
    return "\(s / 60):" + (r < 10 ? "0" : "") + "\(r)"
}
