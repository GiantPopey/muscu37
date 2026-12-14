import SwiftUI

/// Muscles travaillés par exercice : planche anatomique (homme ou femme) avec les portions colorées.
enum Anatomy {
    static let portions: [String: String] = [
        "pec_haut": String(localized: "Pectoral, faisceau haut (claviculaire)"),
        "pec_mil": String(localized: "Pectoral, faisceau milieu (sternal)"),
        "pec_bas": String(localized: "Pectoral, faisceau bas (abdominal)"),
        "delt_ant": String(localized: "Deltoïde avant"),
        "delt_lat": String(localized: "Deltoïde côté"),
        "delt_post": String(localized: "Deltoïde arrière"),
        "biceps": String(localized: "Biceps"),
        "triceps": String(localized: "Triceps"),
        "avantbras": String(localized: "Avant-bras"),
        "traps": String(localized: "Trapèzes"),
        "infra": String(localized: "Coiffe des rotateurs (infra-épineux)"),
        "dorsaux": String(localized: "Grand dorsal"),
        "lombaires": String(localized: "Lombaires"),
        "abdos": String(localized: "Grand droit de l'abdomen"),
        "obliques": String(localized: "Obliques"),
        "fess_max": String(localized: "Grand fessier"),
        "fess_moy": String(localized: "Moyen fessier"),
        "quad": String(localized: "Quadriceps"),
        "adducteurs": String(localized: "Adducteurs"),
        "ischios": String(localized: "Ischio-jambiers"),
        "mollets": String(localized: "Mollets")
    ]

    /// Exercice → (muscles principaux, muscles en soutien)
    static let map: [String: ([String], [String])] = [
        "devInc": (["pec_haut"], ["pec_mil", "delt_ant", "triceps"]),
        "pouHaut": (["dorsaux"], ["biceps", "delt_post", "traps"]),
        "devMach": (["pec_mil"], ["pec_haut", "pec_bas", "delt_ant", "triceps"]),
        "rowing": (["traps", "dorsaux", "delt_post"], ["biceps", "infra"]),
        "poulPecs": (["pec_mil", "pec_bas"], ["pec_haut", "delt_ant"]),
        "biceps": (["biceps"], ["avantbras"]),
        "elevLat": (["delt_lat"], ["traps", "delt_ant"]),
        "triceps": (["triceps"], ["avantbras"]),
        "poulAbdos": (["abdos"], ["obliques"]),
        "releves": (["abdos"], ["obliques"]),
        "shrugs": (["traps"], ["avantbras"]),
        "machAbdos": (["abdos"], ["obliques"]),
        "squat": (["quad", "fess_max"], ["adducteurs", "lombaires", "ischios"]),
        "legExt": (["quad"], []),
        "legCurl": (["ischios"], ["mollets"]),
        "poulFess": (["fess_max", "fess_moy"], ["ischios"]),
        "mollets": (["mollets"], []),
        "basDos": (["lombaires"], ["fess_max", "ischios"]),
        "devEp": (["delt_ant", "delt_lat"], ["triceps", "traps"]),
        "machEp": (["delt_lat"], ["delt_ant", "traps"]),
        "facePull": (["delt_post", "infra"], ["traps"]),
        "rdl": (["ischios", "fess_max"], ["lombaires", "avantbras"]),
        "presse": (["quad", "fess_max"], ["adducteurs", "ischios"]),
        "hipThrust": (["fess_max"], ["ischios", "fess_moy"]),
        "avantBras": (["avantbras"], [])
    ]

    static func known(_ ex: String) -> Bool { map[ex] != nil }
}

/// Planche anatomique : face, profil et dos, muscles de l'exercice en couleur
struct MuscleMap: View {
    @Environment(Store.self) private var store
    let ex: String
    var body: some View {
        let s = store.data.profile.sex == "f" ? "f" : "h"
        ZStack {
            Image("anat_\(s)").resizable().scaledToFit()
            if Anatomy.known(ex) { Image("anat_\(s)_\(ex)").resizable().scaledToFit() }
        }
        .accessibilityLabel(Text("Muscles travaillés : \(MuscleLegend.names(ex))"))
    }
}

struct MuscleLegend: View {
    let ex: String
    static func names(_ ex: String) -> String {
        (Anatomy.map[ex]?.0 ?? []).compactMap { Anatomy.portions[$0] }.joined(separator: ", ")
    }
    var body: some View {
        let m = Anatomy.map[ex] ?? ([], [])
        VStack(alignment: .leading, spacing: 6) {
            if !m.0.isEmpty {
                Text("Travaillé surtout").sectionLabel()
                ForEach(m.0, id: \.self) { k in row(T.accent, Anatomy.portions[k] ?? k) }
            }
            if !m.1.isEmpty {
                Text("En soutien").sectionLabel().padding(.top, 6)
                ForEach(m.1, id: \.self) { k in row(Color(hex: 0xF59AAE), Anatomy.portions[k] ?? k) }
            }
        }
    }
    private func row(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 12, height: 12)
            Text(t).font(.subheadline)
        }
    }
}

/// Fiche « Muscles travaillés » (ouverte depuis le coach)
struct MuscleSheet: View {
    @Environment(\.dismiss) private var dismiss
    let ex: String
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if ExerciseAnimation.available(ex) {
                        ExerciseAnimation(ex: ex).frame(height: 200).frame(maxWidth: .infinity)
                    }
                    MuscleMap(ex: ex).padding(8).background(RoundedRectangle(cornerRadius: 20).fill(.white))
                    MuscleLegend(ex: ex).padding(16).card()
                }
                .padding(16)
            }
            .background(T.bg)
            .navigationTitle(P.name(ex))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fermer") { dismiss() } } }
        }
    }
}

// MARK: Animation de l'exercice (bonhomme noir, muscle travaillé en framboise)

struct ExerciseAnimation: View {
    let ex: String
    var paused = false
    static func available(_ ex: String) -> Bool { ["squat", "biceps", "devInc"].contains(ex) }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: paused)) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Pose.cycle)
                let k = min(size.width / 240, size.height / 220)
                ctx.translateBy(x: (size.width - 240 * k) / 2, y: (size.height - 220 * k) / 2)
                ctx.scaleBy(x: k, y: k)
                Pose.draw(ex, t: t, in: &ctx)
            }
        }
        .accessibilityHidden(true)
    }
}

enum Pose {
    static let cycle = 3.5
    static let ink = Color(hex: 0x1E1E22)
    static let hi = T.accent
    static let plate = Color(hex: 0x8E8E96)
    static let hub = Color(hex: 0x3A3A40)
    static let bench = Color(hex: 0xC9C9CF)
    static let g: CGFloat = 206
    static let pr: CGFloat = 16
    static let shin: CGFloat = 50, thigh: CGFloat = 52, torso: CGFloat = 60, ua: CGFloat = 33, fa: CGFloat = 31, head: CGFloat = 13

    static func ease(_ x: Double) -> Double { x * x * (3 - 2 * x) }
    /// 0 → 1 : excentrique 2 s puis concentrique 1 s (down), ou l'inverse (up)
    static func phase(_ t: Double, down: Bool) -> Double {
        if t < 0.3 { return 0 }
        if down {
            if t < 2.3 { return ease((t - 0.3) / 2) }
            if t < 2.5 { return 1 }
            return 1 - ease((t - 2.5) / 1)
        }
        if t < 1.3 { return ease(t - 0.3) }
        if t < 1.5 { return 1 }
        return 1 - ease((t - 1.5) / 2)
    }
    static func lerp(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }
    /// Point à distance l selon un angle en degrés (0 = vers le haut, positif = vers la droite)
    static func pol(_ p: CGPoint, _ l: CGFloat, _ deg: Double) -> CGPoint {
        let r = deg * .pi / 180
        return CGPoint(x: p.x + l * CGFloat(sin(r)), y: p.y - l * CGFloat(cos(r)))
    }

    static func line(_ ctx: inout GraphicsContext, _ a: CGPoint, _ b: CGPoint, _ w: CGFloat, _ c: Color, outline: Bool = false) {
        var p = Path(); p.move(to: a); p.addLine(to: b)
        if outline { ctx.stroke(p, with: .color(.white), style: StrokeStyle(lineWidth: w + 4, lineCap: .round)) }
        ctx.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: w, lineCap: .round))
    }
    static func dot(_ ctx: inout GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ col: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(col))
    }
    static func weight(_ ctx: inout GraphicsContext, _ c: CGPoint) {
        dot(&ctx, c, pr + 2, .white)
        dot(&ctx, c, pr, plate)
        dot(&ctx, c, 4.5, hub)
    }

    static func draw(_ ex: String, t: Double, in ctx: inout GraphicsContext) {
        var floor = Path(); floor.move(to: CGPoint(x: 20, y: g + 1)); floor.addLine(to: CGPoint(x: 220, y: g + 1))
        ctx.stroke(floor, with: .color(Color(hex: 0xD8D8DC)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        switch ex {
        case "squat": squat(t, &ctx)
        case "biceps": curl(t, &ctx)
        case "devInc": incline(t, &ctx)
        default: break
        }
    }

    static func squat(_ t: Double, _ ctx: inout GraphicsContext) {
        let k = phase(t, down: true)
        let ank = CGPoint(x: 112, y: g - 6)
        let knee = pol(ank, shin, lerp(4, 38, k))
        let hip = pol(knee, thigh, lerp(-3, -86, k))
        let lean = lerp(6, 42, k)
        let sh = pol(hip, torso, lean)
        let head = pol(sh, 22, lean * 0.5 + 6)
        let r = lean * .pi / 180
        let bar = CGPoint(x: sh.x - 12 * CGFloat(cos(r)) - 3 * CGFloat(sin(r)), y: sh.y - 12 * CGFloat(sin(r)) + 3 * CGFloat(cos(r)))
        let elbow = CGPoint(x: sh.x - 20 * CGFloat(sin(r)) - 4, y: sh.y + 20 * CGFloat(cos(r)))
        let hand = CGPoint(x: bar.x + 5, y: bar.y + 3)
        line(&ctx, ank, CGPoint(x: ank.x + 18, y: g - 1), 9, ink)
        line(&ctx, knee, ank, 13, ink)
        line(&ctx, hip, knee, 16, hi, outline: true)
        weight(&ctx, bar)
        line(&ctx, hip, sh, 22, ink)
        dot(&ctx, CGPoint(x: hip.x - 6, y: hip.y + 2), 10, hi)
        dot(&ctx, head, Self.head, ink)
        line(&ctx, sh, elbow, 10, ink, outline: true)
        line(&ctx, elbow, hand, 9, ink, outline: true)
    }

    static func curl(_ t: Double, _ ctx: inout GraphicsContext) {
        let k = phase(t, down: false)
        let ank = CGPoint(x: 120, y: g - 6)
        let hip = CGPoint(x: 120, y: g - 6 - shin - thigh + 1)
        let knee = CGPoint(x: 121, y: (ank.y + hip.y) / 2)
        let sh = pol(hip, torso, 0)
        let head = pol(sh, 22, 0)
        let elbow = CGPoint(x: sh.x + 6, y: sh.y + ua - 1)
        let hand = pol(elbow, fa, lerp(172, 30, k))
        line(&ctx, ank, CGPoint(x: ank.x + 18, y: g - 1), 9, ink)
        line(&ctx, knee, ank, 13, ink)
        line(&ctx, hip, knee, 16, ink, outline: true)
        line(&ctx, hip, sh, 22, ink)
        dot(&ctx, head, Self.head, ink)
        line(&ctx, sh, elbow, 10, hi, outline: true)
        line(&ctx, elbow, hand, 9, ink, outline: true)
        weight(&ctx, hand)
    }

    static func incline(_ t: Double, _ ctx: inout GraphicsContext) {
        let k = phase(t, down: true)
        let ang = -58.0
        let seat = CGPoint(x: 118, y: g - 62)
        let top = pol(seat, 92, ang)
        line(&ctx, CGPoint(x: seat.x + 2, y: seat.y + 12), CGPoint(x: top.x - 6, y: top.y + 10), 12, bench)
        line(&ctx, CGPoint(x: seat.x - 4, y: seat.y + 12), CGPoint(x: seat.x + 44, y: seat.y + 12), 12, bench)
        line(&ctx, CGPoint(x: seat.x + 14, y: seat.y + 18), CGPoint(x: seat.x + 14, y: g), 6, bench)
        line(&ctx, CGPoint(x: seat.x - 34, y: seat.y + 30), CGPoint(x: seat.x - 40, y: g), 6, bench)
        let hip = seat, knee = CGPoint(x: seat.x + thigh, y: seat.y - 2), ank = CGPoint(x: knee.x + 6, y: g - 6)
        let sh = pol(hip, torso, ang), head = pol(sh, 22, ang + 8)
        let el = pol(sh, ua, lerp(8, 118, k)), hand = pol(el, fa, lerp(4, -8, k))
        let r = ang * .pi / 180
        let nx = CGFloat(cos(r)), ny = CGFloat(sin(r))
        let c1 = pol(hip, torso * 0.6, ang), c2 = pol(hip, torso * 0.97, ang)
        line(&ctx, ank, CGPoint(x: ank.x + 18, y: g - 1), 9, ink)
        line(&ctx, knee, ank, 13, ink)
        line(&ctx, hip, knee, 16, ink, outline: true)
        line(&ctx, hip, sh, 22, ink)
        line(&ctx, CGPoint(x: c1.x + nx * 5, y: c1.y + ny * 5), CGPoint(x: c2.x + nx * 5, y: c2.y + ny * 5), 11, hi)
        dot(&ctx, head, Self.head, ink)
        line(&ctx, sh, el, 10, ink, outline: true)
        line(&ctx, el, hand, 9, ink, outline: true)
        weight(&ctx, hand)
    }
}
