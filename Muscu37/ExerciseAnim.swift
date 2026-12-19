import SwiftUI

/// Animations d'exercices décrites par des données (AnimData.swift, généré depuis scripts/animations/spec.py).
/// Cinématique directe à longueurs fixes, et cinématique inverse quand une machine impose un trajet droit (rail).
/// Le même moteur existe en Python (scripts/animations/engine.py) pour les contrôles et les aperçus ;
/// AnimTests rejoue ici les mêmes contrôles sur le code livré.
struct IKPath {
    var fr: CGPoint
    var to: CGPoint
    var abs: Bool
    var at: String?
}

enum AnimProp {
    case line(CGPoint, CGPoint, CGFloat, UInt32)
    case cable(CGPoint, String)
    case weight(String), bar(String), handle(String), plate(String)
    case pad(String, CGPoint, CGFloat)
    /// Haltère tenu à la verticale (prise neutre)
    case dumbbell(String)
    /// Trait attaché à une articulation (barre posée sur les épaules qui descend avec elles)
    case jline(String, CGPoint, CGPoint, CGFloat, UInt32)
    /// Levier ancré au sol dont le bout suit une articulation (barre inclinée qui bascule avec les épaules)
    case lever(CGPoint, String, CGPoint, CGFloat, UInt32)
}

struct AnimSpec {
    enum View { case side, front, prone }
    var down: Bool
    var view: View
    var root: String
    var pos: CGPoint
    var a: [String: (Double, Double)]
    var armIK: IKPath?
    var legIK: IKPath?
    var shIK: IKPath?
    var hipAt: CGPoint?
    var armRel: Bool
    var elbowUp: Bool
    var both: Bool
    var foreScale: Double
    /// Presse : angle du rail ; le pied reste à plat sur un plateau perpendiculaire
    var plate: Double?
    /// Pédalage : pieds sur le cercle des pédales (centre, rayon, tours par cycle) ; la jambe du fond à l'opposé
    var pedal: (c: CGPoint, r: CGFloat, tours: Double)?
    /// Le rail doit passer par cette articulation (on pousse dans l'axe des jambes)
    var railThrough: String?
    var props: [AnimProp]
    var hi: [String]
    var fixed: [String]
    var rail: String?
    var vertical: String?
    var arm: String
    var minAmp: Double
}

enum AnimEngine {
    static let len: [String: CGFloat] = ["shin": 50, "thigh": 52, "torso": 60, "up": 33, "fore": 31, "neck": 22, "foot": 18, "palm": 11]
    static let g: CGFloat = 206
    /// Marge au-dessus du cadre 240 × 220 (têtes et bras levés)
    static let top: CGFloat = 12

    static func pol(_ p: CGPoint, _ l: CGFloat, _ deg: Double) -> CGPoint {
        let r = deg * .pi / 180
        return CGPoint(x: p.x + l * CGFloat(sin(r)), y: p.y - l * CGFloat(cos(r)))
    }
    static func lerp(_ a: CGFloat, _ b: CGFloat, _ k: Double) -> CGFloat { a + (b - a) * CGFloat(k) }
    static func cross(_ u: CGPoint, _ v: CGPoint) -> CGFloat { u.x * v.y - u.y * v.x }
    static func sub(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
    static func dist(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

    /// Milieu d'une chaîne à 2 segments ; `want` = signe voulu du sens de pliage
    static func ik(_ a: CGPoint, _ b: CGPoint, _ l1: CGFloat, _ l2: CGFloat, _ want: CGFloat) -> CGPoint {
        let dx = b.x - a.x, dy = b.y - a.y
        let d = max(1e-6, min(hypot(dx, dy), l1 + l2 - 1e-3))
        let c = max(-1, min(1, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)))
        let base = atan2(dy, dx)
        var m = a
        for s in [CGFloat(1), -1] {
            let ang = base + s * acos(c)
            m = CGPoint(x: a.x + l1 * cos(ang), y: a.y + l1 * sin(ang))
            if cross(sub(m, a), sub(b, m)) * want >= 0 { return m }
        }
        return m
    }

    /// Avancement du mouvement à l'instant t : aller-retour, ou tour complet régulier pour le pédalage
    static func k(_ s: AnimSpec, _ t: Double) -> Double {
        if s.pedal != nil { return (t / Pose.cycle).truncatingRemainder(dividingBy: 1) }
        return Pose.phase(t, down: s.down)
    }

    static func joints(_ s: AnimSpec, _ k: Double) -> [String: CGPoint] {
        func v(_ n: String, _ def: Double = 0) -> Double { guard let r = s.a[n] else { return def }; return r.0 + (r.1 - r.0) * k }
        func path(_ t: IKPath, _ J: [String: CGPoint], _ origin: CGPoint) -> CGPoint {
            let o = t.at.flatMap { J[$0] } ?? (t.abs ? .zero : origin)
            return CGPoint(x: o.x + lerp(t.fr.x, t.to.x, k), y: o.y + lerp(t.fr.y, t.to.y, k))
        }
        var J: [String: CGPoint] = [:]
        if s.view == .front {
            let hip = CGPoint(x: 120, y: g - 6 - len["shin"]! - len["thigh"]!)
            let shY = hip.y - len["torso"]!
            J["hip"] = hip; J["sh"] = CGPoint(x: 138, y: shY + 4); J["shL"] = CGPoint(x: 102, y: shY + 4)
            J["head"] = CGPoint(x: 120, y: shY - 20); J["ankle"] = CGPoint(x: 132, y: g - 6); J["ankleL"] = CGPoint(x: 108, y: g - 6)
            // Assis à la machine (vue de face) : cuisses vers nous, les genoux s'écartent ou se rapprochent
            if s.a["spread"] != nil {
                let sp = CGFloat(v("spread")), hy = g - 6 - len["shin"]! - 14, sy = hy - len["torso"]!
                J["hip"] = CGPoint(x: 120, y: hy); J["sh"] = CGPoint(x: 138, y: sy + 4); J["shL"] = CGPoint(x: 102, y: sy + 4)
                J["head"] = CGPoint(x: 120, y: sy - 20)
                J["kneeS"] = CGPoint(x: 128 + sp, y: hy + 14); J["kneeSL"] = CGPoint(x: 112 - sp, y: hy + 14)
                J["ankle"] = CGPoint(x: 128 + sp, y: hy + 14 + len["shin"]!); J["ankleL"] = CGPoint(x: 112 - sp, y: hy + 14 + len["shin"]!)
            }
            // Jambe tendue qui pivote à la hanche (adducteurs)
            if s.a["leg"] != nil { J["ankle"] = pol(hip, len["shin"]! + len["thigh"]!, v("leg")) }
            // Buste qui tourne face à nous : la carrure se rétrécit et pivote, la tête suit
            if s.a["rot"] != nil {
                let r = v("rot") * .pi / 180, half = CGFloat(18 * cos(r)), off = CGFloat(9 * sin(r))
                J["sh"] = CGPoint(x: 120 + off + half, y: J["sh"]!.y); J["shL"] = CGPoint(x: 120 + off - half, y: J["shL"]!.y)
                J["head"] = CGPoint(x: 120 + off * 1.4, y: J["head"]!.y)
            }
            // Deux mains sur la même poignée (trajet absolu)
            if let t = s.armIK {
                let h = CGPoint(x: lerp(t.fr.x, t.to.x, k), y: lerp(t.fr.y, t.to.y, k))
                // Bras tendus vers l'avant : vus de face, ils paraissent raccourcis mais restent droits (coude au milieu)
                let mid = { (a: CGPoint, b: CGPoint) in CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
                J["hand"] = h; J["elbow"] = mid(J["sh"]!, h)
                J["handL"] = h; J["elbowL"] = mid(J["shL"]!, h)
                return J
            }
            J["elbow"] = pol(J["sh"]!, len["up"]!, v("up"))
            J["hand"] = pol(J["elbow"]!, len["fore"]! * CGFloat(s.foreScale), v("fore"))
            if s.both {
                J["elbowL"] = pol(J["shL"]!, len["up"]!, -v("up"))
                J["handL"] = pol(J["elbowL"]!, len["fore"]!, -v("fore"))
            }
            return J
        }
        switch s.root {
        case "ankle":
            J["ankle"] = s.pos
            J["knee"] = pol(s.pos, len["shin"]!, v("shin"))
            // Talon au sol, la pointe du pied bouge (relevés de pointes)
            if s.a["foot"] != nil { J["toe"] = pol(s.pos, len["foot"]!, v("foot")) }
            if s.shIK == nil { J["hip"] = pol(J["knee"]!, len["thigh"]!, v("thigh")) }
        case "toe":
            J["toe"] = s.pos
            J["ankle"] = pol(s.pos, len["foot"]!, v("foot"))
            if let h = s.hipAt {
                J["hip"] = h; J["knee"] = ik(h, J["ankle"]!, len["thigh"]!, len["shin"]!, 1)
            } else {
                J["knee"] = pol(J["ankle"]!, len["shin"]!, v("shin")); J["hip"] = pol(J["knee"]!, len["thigh"]!, v("thigh"))
            }
        case "shoulder":
            J["sh"] = s.pos
            J["hip"] = pol(s.pos, len["torso"]!, v("torso"))
        default:
            J["hip"] = s.pos
        }
        if let p = s.pedal, let hip = J["hip"] {
            let th = 360 * p.tours * k
            J["crank"] = p.c
            J["ankle"] = pol(p.c, p.r, th); J["knee"] = ik(hip, J["ankle"]!, len["thigh"]!, len["shin"]!, 1)
            J["ankle2"] = pol(p.c, p.r, th + 180); J["knee2"] = ik(hip, J["ankle2"]!, len["thigh"]!, len["shin"]!, 1)
        } else if s.root == "hip" || s.root == "shoulder" {
            if let t = s.legIK {
                J["ankle"] = path(t, J, J["hip"]!)
                J["knee"] = ik(J["hip"]!, J["ankle"]!, len["thigh"]!, len["shin"]!, 1)
            } else {
                J["knee"] = pol(J["hip"]!, len["thigh"]!, v("thigh")); J["ankle"] = pol(J["knee"]!, len["shin"]!, v("shin"))
            }
        }
        var tor = v("torso")
        if let t = s.shIK {
            let sh = CGPoint(x: lerp(t.fr.x, t.to.x, k), y: lerp(t.fr.y, t.to.y, k))
            J["sh"] = sh
            let hip = ik(J["knee"]!, sh, len["thigh"]!, len["torso"]!, 1)
            J["hip"] = hip
            tor = atan2(Double(sh.x - hip.x), Double(hip.y - sh.y)) * 180 / .pi
            J["head"] = pol(sh, len["neck"]!, tor * 0.5 + 4)
        } else if s.root != "shoulder" {
            var sh = pol(J["hip"]!, len["torso"]!, tor)
            J["head"] = pol(sh, len["neck"]!, s.a["head"] == nil ? tor * 0.5 + 4 : v("head"))
            // Haussement d'épaules : seules les épaules montent, la tête reste en place
            sh.y -= CGFloat(v("lift"))
            J["sh"] = sh
        } else {
            J["head"] = pol(J["sh"]!, 16, v("head"))
        }
        if let t = s.armIK {
            J["hand"] = path(t, J, J["sh"]!)
            J["elbow"] = ik(J["sh"]!, J["hand"]!, len["up"]!, len["fore"]!, s.elbowUp ? 1 : -1)
        } else {
            let rel = s.armRel ? tor : 0
            J["elbow"] = pol(J["sh"]!, len["up"]!, v("up") + rel)
            J["hand"] = pol(J["elbow"]!, len["fore"]!, v("fore") + rel)
        }
        if let pa = s.plate, let ank = J["ankle"] {
            let toe = pol(ank, len["foot"]!, pa - 90)
            let u = pol(.zero, 1, pa)
            J["toe"] = toe
            J["plateC"] = CGPoint(x: (ank.x + toe.x) / 2 + u.x * 7, y: (ank.y + toe.y) / 2 + u.y * 7)
        }
        // De profil : bras du fond tendu, angle absolu (le poids pend vers le sol)
        if s.a["upL"] != nil, let sh = J["sh"] {
            let shL = CGPoint(x: sh.x - 3, y: sh.y + 2)
            J["shL"] = shL; J["elbowL"] = pol(shL, len["up"]!, v("upL")); J["handL"] = pol(J["elbowL"]!, len["fore"]!, v("foreL"))
        }
        // De profil, deux mains sur la même poignée ; « twist » : l'épaule du fond bouge quand le buste tourne
        if s.both, s.armIK != nil, let sh = J["sh"], let h = J["hand"] {
            let shL = CGPoint(x: sh.x + CGFloat(v("twist")), y: sh.y + 2)
            J["shL"] = shL; J["handL"] = h; J["elbowL"] = ik(shL, h, len["up"]!, len["fore"]!, -1)
        }
        if s.a["palm"] != nil { J["handEnd"] = pol(J["hand"]!, len["palm"]!, v("palm")) }
        if s.a["thigh2"] != nil {
            J["knee2"] = pol(J["hip"]!, len["thigh"]!, v("thigh2"))
            J["ankle2"] = pol(J["knee2"]!, len["shin"]!, v("shin2"))
        }
        return J
    }

    // MARK: Dessin (même style que les trois premières animations)

    static func draw(_ s: AnimSpec, t: Double, in ctx: inout GraphicsContext) {
        let J = joints(s, k(s, t))
        let hi = Set(s.hi)
        func line(_ a: CGPoint, _ b: CGPoint, _ w: CGFloat, _ c: Color, outline: Bool = false) { Pose.line(&ctx, a, b, w, c, outline: outline) }
        func dot(_ p: CGPoint, _ r: CGFloat, _ c: Color) { Pose.dot(&ctx, p, r, c) }
        func col(_ seg: String) -> Color { hi.contains(seg) ? Pose.hi : Pose.ink }
        for p in s.props {
            switch p {
            case let .line(a, b, w, c): line(a, b, w, Color(hex: c))
            case let .cable(a, j): if let q = J[j] { line(a, q, 2, Pose.plate); dot(a, 5, Pose.hub) }
            case let .lever(a, j, o, w, c):
                if let q = J[j] { line(a, CGPoint(x: q.x + o.x, y: q.y + o.y), w, Color(hex: c)); dot(a, 6, Color(hex: 0x9A9AA2)) }
            case let .jline(j, a, b, w, c):
                if let q = J[j] { line(CGPoint(x: q.x + a.x, y: q.y + a.y), CGPoint(x: q.x + b.x, y: q.y + b.y), w, Color(hex: c)) }
            default: break
            }
        }
        if s.view == .front {
            let hip = J["hip"]!, sh = J["sh"]!, shL = J["shL"]!
            let seated = J["kneeS"] != nil
            if let kR = J["kneeS"], let kL = J["kneeSL"] {
                // Assis : cuisses vers nous (les deux travaillent), tibias verticaux, pieds sur les repose-pieds
                let th = hi.contains("thigh")
                for (k, h, a, dx) in [(kL, CGPoint(x: 112, y: hip.y), J["ankleL"]!, -14.0), (kR, CGPoint(x: 128, y: hip.y), J["ankle"]!, 14.0)] {
                    line(k, a, 12, Pose.ink); line(a, CGPoint(x: a.x + CGFloat(dx) * 0.6, y: a.y + 2), 9, Pose.ink)
                    line(h, k, 18, th ? Pose.hi : Pose.ink, outline: th)
                }
            } else {
                line(J["ankleL"]!, hip, 14, Pose.ink)
            }
            line(hip, CGPoint(x: (sh.x + shL.x) / 2, y: sh.y), 24, Pose.ink)
            // Abdos et obliques : bas du buste ; adducteurs : la jambe qui travaille
            if hi.contains("abs") { line(CGPoint(x: hip.x, y: hip.y - 4), CGPoint(x: hip.x, y: hip.y - 28), 20, Pose.hi) }
            if !seated { line(J["ankle"]!, hip, 14, hi.contains("thigh") ? Pose.hi : Pose.ink, outline: hi.contains("thigh")) }
            line(shL, sh, 14, Pose.ink)
            dot(J["head"]!, Pose.head, Pose.ink)
            if hi.contains("chest") { line(CGPoint(x: 112, y: sh.y + 10), CGPoint(x: 128, y: sh.y + 10), 12, Pose.hi) }
            if let e = J["elbowL"], let h = J["handL"] {
                line(shL, e, 10, Pose.ink, outline: true); line(e, h, 9, Pose.ink, outline: true)
            } else {
                line(shL, CGPoint(x: shL.x - 4, y: shL.y + 60), 10, Pose.ink, outline: true)
            }
            line(sh, J["elbow"]!, 10, Pose.ink, outline: true); line(J["elbow"]!, J["hand"]!, 9, Pose.ink, outline: true)
            if hi.contains("shoulder") {
                dot(sh, 8, Pose.hi)
                if J["handL"] != nil { dot(shL, 8, Pose.hi) }   // les deux bras travaillent
            }
        } else {
            let hip = J["hip"]!, sh = J["sh"]!, knee = J["knee"]!, ank = J["ankle"]!
            // Bras du fond (deux mains sur la même poignée), derrière le corps
            if let sL = J["shL"], let e = J["elbowL"], let h = J["handL"] {
                line(sL, e, 10, Pose.far, outline: true); line(e, h, 9, Pose.far, outline: true)
            }
            if let k2 = J["knee2"], let a2 = J["ankle2"] {
                // Pédalage : jambe du fond en gris, pour lire les deux jambes
                let fc = s.pedal != nil ? Pose.far : Pose.ink
                // Les deux cuisses travaillent : celle du fond en rouge terne (profondeur)
                let tc = s.pedal != nil && hi.contains("thigh") ? Pose.farHi : fc
                line(hip, k2, 15, tc, outline: true); line(k2, a2, 12, fc, outline: true)
                if s.pedal != nil { line(a2, CGPoint(x: a2.x + 18, y: a2.y + 5), 9, fc) }
            }
            if let toe = J["toe"] { line(ank, toe, 9, Pose.ink) } else if s.view != .prone { line(ank, CGPoint(x: ank.x + 18, y: ank.y + 5), 9, Pose.ink) }
            line(knee, ank, 13, col("shin"))
            line(hip, knee, 16, col("thigh"), outline: true)
            line(hip, sh, 22, Pose.ink)
            // Avant du buste : axe hanche → épaule tourné d'un quart de tour vers l'avant
            let d = sub(sh, hip), n = max(hypot(d.x, d.y), 1)
            let fwd = CGPoint(x: -d.y / n, y: d.x / n)
            func mark(_ f0: CGFloat, _ f1: CGFloat, _ side: CGFloat) {
                line(CGPoint(x: hip.x + d.x * f0 + fwd.x * 6 * side, y: hip.y + d.y * f0 + fwd.y * 6 * side),
                     CGPoint(x: hip.x + d.x * f1 + fwd.x * 6 * side, y: hip.y + d.y * f1 + fwd.y * 6 * side), 10, Pose.hi)
            }
            if hi.contains("torsoFront") { mark(0.55, 0.95, 1) }
            // Abdos : bas de l'avant du buste (le haut, c'est la poitrine)
            if hi.contains("abs") { mark(0.1, 0.5, 1) }
            if hi.contains("torsoBack") { mark(0.2, 0.9, -1) }
            if hi.contains("traps") { mark(0.85, 1.05, -1) }
            if hi.contains("glute") { dot(CGPoint(x: hip.x - fwd.x * 6, y: hip.y - fwd.y * 6), 10, Pose.hi) }
            // Cardio (vélo) : un cœur sur la poitrine, en retrait du bras ; même tracé que scripts/animations/render.py
            if hi.contains("heart") {
                let c = CGPoint(x: hip.x + d.x * 0.6 - fwd.x * 2.5, y: hip.y + d.y * 0.6 - fwd.y * 2.5)
                // Battement ≈ 72/min (double coup), comme la fiche cœur et poumons
                let ph = (t * 1.2).truncatingRemainder(dividingBy: 1)
                let b = 1 + 0.3 * max(exp(-pow((ph - 0.08) / 0.05, 2)), 0.6 * exp(-pow((ph - 0.25) / 0.05, 2)))
                // Cœur arrondi, contour blanc (style autocollant du bonhomme)
                let r = 6.2 * b
                var h = Path()
                h.move(to: CGPoint(x: c.x, y: c.y + r * 0.95))
                h.addCurve(to: CGPoint(x: c.x, y: c.y - r * 0.35), control1: CGPoint(x: c.x - r * 1.25, y: c.y + r * 0.15), control2: CGPoint(x: c.x - r * 1.05, y: c.y - r * 0.95))
                h.addCurve(to: CGPoint(x: c.x, y: c.y + r * 0.95), control1: CGPoint(x: c.x + r * 1.05, y: c.y - r * 0.95), control2: CGPoint(x: c.x + r * 1.25, y: c.y + r * 0.15))
                h.closeSubpath()
                ctx.stroke(h, with: .color(.white), lineWidth: 3)
                ctx.fill(h, with: .color(Pose.hi))
            }
            if hi.contains("shoulder") { dot(sh, 8, Pose.hi) }
            if hi.contains("shoulderBack") { dot(CGPoint(x: sh.x - fwd.x * 4, y: sh.y - fwd.y * 4), 8, Pose.hi) }
            dot(J["head"]!, Pose.head, Pose.ink)
            line(sh, J["elbow"]!, 10, col("upper"), outline: true)
            line(J["elbow"]!, J["hand"]!, 9, col("fore"), outline: true)
            if let e = J["handEnd"] { line(J["hand"]!, e, 8, Pose.ink, outline: true) }
        }
        if let pa = s.plate, let c = J["plateC"] {
            let u = pol(.zero, 1, pa), v = CGPoint(x: -u.y, y: u.x)
            line(CGPoint(x: c.x - v.x * 24, y: c.y - v.y * 24), CGPoint(x: c.x + v.x * 24, y: c.y + v.y * 24), 8, Color(hex: 0x9A9AA2))
        }
        for p in s.props {
            switch p {
            case let .weight(j): if let q = J[j] { Pose.weight(&ctx, q) }
            case let .dumbbell(j):
                if let q = J[j] {
                    line(CGPoint(x: q.x, y: q.y - 15), CGPoint(x: q.x, y: q.y + 15), 5, Pose.hub)
                    for y in [-15.0, 15.0] { dot(CGPoint(x: q.x, y: q.y + CGFloat(y)), 9, .white); dot(CGPoint(x: q.x, y: q.y + CGFloat(y)), 7.5, Pose.plate) }
                }
            case let .bar(j): if let q = J[j] { line(CGPoint(x: q.x - 14, y: q.y), CGPoint(x: q.x + 14, y: q.y), 5, Pose.hub) }
            case let .handle(j): if let q = J[j] { dot(q, 5, Pose.hub) }
            case let .plate(j): if let q = J[j] { line(CGPoint(x: q.x - 14, y: q.y + 14), CGPoint(x: q.x + 16, y: q.y - 16), 8, Color(hex: 0x9A9AA2)) }
            case let .pad(j, o, r): if let q = J[j] { dot(CGPoint(x: q.x + o.x, y: q.y + o.y), r, Color(hex: 0xB5B5BC)) }
            default: break
            }
        }
    }
}
