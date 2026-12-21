import SwiftUI

/// Muscles travaillés par exercice : planche anatomique (homme ou femme) avec les portions colorées.
enum Anatomy {
    static let portions: [String: String] = [
        "pec_haut": String(localized: "Haut des pectoraux"),
        "pec_mil": String(localized: "Milieu des pectoraux"),
        "pec_bas": String(localized: "Bas des pectoraux"),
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
        "mollets": String(localized: "Mollets"),
        "tibial": String(localized: "Jambier antérieur et extenseurs des orteils"),
        "peroniers": String(localized: "Péroniers")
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
        "squat": (["quad", "fess_max"], ["lombaires", "ischios"]),
        "legExt": (["quad"], []),
        "legCurl": (["ischios"], ["mollets"]),
        "poulFess": (["fess_max", "fess_moy"], ["ischios"]),
        "mollets": (["mollets"], ["peroniers"]),
        "basDos": (["lombaires"], ["fess_max", "ischios"]),
        "devEp": (["delt_ant", "delt_lat"], ["triceps", "traps"]),
        "machEp": (["delt_lat"], ["delt_ant", "traps"]),
        "facePull": (["delt_post", "infra"], ["traps"]),
        "rdl": (["ischios", "fess_max"], ["lombaires", "avantbras"]),
        "presse": (["quad", "fess_max"], ["ischios"]),
        "hipThrust": (["fess_max"], ["ischios", "fess_moy"]),
        "avantBras": (["avantbras"], []),
        "relevesPointes": (["tibial"], []),
        "adduct": (["adducteurs"], []),
        "rotPoulie": (["obliques"], ["abdos"]),
        "tirageHoriz": (["dorsaux", "traps"], ["biceps", "delt_post", "avantbras"]),
        "tirageVertSerre": (["dorsaux"], ["biceps", "traps", "delt_post"]),
        "curlBarre": (["biceps"], ["avantbras"]),
        "curlMarteau": (["biceps", "avantbras"], []),
        "tricepsPronation": (["triceps"], ["avantbras"]),
        "tricepsSupination": (["triceps"], ["avantbras"]),
        "elevLatHalt": (["delt_lat"], ["traps", "delt_ant"]),
        "rotPoulieBasse": (["obliques"], ["abdos", "delt_ant"]),
        "velo": ([], []),   // cardio : cœur et poumons, pas de masse musculaire (voir `cardio`)
        "shrugsBarre": (["traps"], ["avantbras", "lombaires"]),
        "superSquat": (["quad"], ["fess_max", "adducteurs"]),
        "fentesHack": (["quad"], ["fess_max", "adducteurs", "fess_moy"]),
        "molletsSuperSquat": (["mollets"], ["peroniers"]),
        "abduct": (["fess_moy"], ["fess_max"]),
        "vLateral": (["obliques"], ["abdos", "lombaires"])
    ]

    static func known(_ ex: String) -> Bool { map[ex] != nil }
    /// Le vélo travaille le cœur et les poumons : une pastille à part, jamais des muscles des jambes
    static func cardio(_ exs: [String]) -> Bool { exs.contains(where: P.cardioEx.contains) }

    /// Groupes musculaires, dans l'ordre d'affichage (haut du corps puis bas)
    static let order = ["pec_haut", "pec_mil", "pec_bas", "delt_ant", "delt_lat", "delt_post", "traps", "dorsaux", "infra",
                        "biceps", "triceps", "avantbras", "abdos", "obliques", "lombaires", "fess_max", "fess_moy",
                        "quad", "adducteurs", "ischios", "mollets", "tibial", "peroniers"]

    /// Noms courts pour les étiquettes (plusieurs portions → un seul muscle)
    static let family: [String: String] = [
        "pec_haut": String(localized: "Pectoraux"), "pec_mil": String(localized: "Pectoraux"), "pec_bas": String(localized: "Pectoraux"),
        "delt_ant": String(localized: "Épaules"), "delt_lat": String(localized: "Épaules"), "delt_post": String(localized: "Épaules"),
        "traps": String(localized: "Trapèzes"), "dorsaux": String(localized: "Grand dorsal"), "infra": String(localized: "Coiffe des rotateurs"),
        "biceps": String(localized: "Biceps"), "triceps": String(localized: "Triceps"), "avantbras": String(localized: "Avant-bras"),
        "abdos": String(localized: "Abdos"), "obliques": String(localized: "Obliques"), "lombaires": String(localized: "Lombaires"),
        "fess_max": String(localized: "Fessiers"), "fess_moy": String(localized: "Fessiers"), "quad": String(localized: "Quadriceps"),
        "adducteurs": String(localized: "Adducteurs"), "ischios": String(localized: "Ischio-jambiers"), "mollets": String(localized: "Mollets"),
        "tibial": String(localized: "Jambier antérieur"), "peroniers": String(localized: "Péroniers")
    ]

    /// Muscles de plusieurs exercices : principaux, puis en soutien (sans ceux déjà principaux)
    static func muscles(_ exs: [String]) -> (primary: [String], support: [String]) {
        var p = Set<String>(), s = Set<String>()
        for e in exs { if let m = map[e] { p.formUnion(m.0); s.formUnion(m.1) } }
        s.subtract(p)
        return (order.filter(p.contains), order.filter(s.contains))
    }

    /// Noms courts sans doublon, dans l'ordre
    static func families(_ groups: [String]) -> [String] {
        var seen = Set<String>(), out: [String] = []
        for g in groups { if let f = family[g], seen.insert(f).inserted { out.append(f) } }
        return out
    }
}

/// Face et dos d'un coup d'œil : muscles principaux en framboise, muscles en soutien en rose
struct MuscleBoard: View {
    @Environment(Store.self) private var store
    let primary: [String]
    let support: [String]
    var body: some View {
        let sx = store.data.profile.sex == "f" ? "f" : "h"
        ZStack {
            Image("anat_fb_\(sx)").resizable().scaledToFit()
            ForEach(support, id: \.self) { g in
                Image("mg_\(sx)_\(g)").resizable().renderingMode(.template).scaledToFit().foregroundStyle(Color(hex: 0xF59AAE))
            }
            ForEach(primary, id: \.self) { g in
                Image("mg_\(sx)_\(g)").resizable().renderingMode(.template).scaledToFit().foregroundStyle(Color(hex: 0xD7193F))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Muscles travaillés : \(Anatomy.families(primary).joined(separator: ", "))"))
    }
}

/// Légende et étiquettes des muscles
struct MuscleChips: View {
    let primary: [String]
    let support: [String]
    var missed: [String] = []
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Label { Text("Principal") } icon: { Circle().fill(Color(hex: 0xD7193F)).frame(width: 10, height: 10) }
                Label { Text("En soutien") } icon: { Circle().fill(Color(hex: 0xF59AAE)).frame(width: 10, height: 10) }
            }
            .font(.caption.weight(.semibold)).foregroundStyle(T.sub)
            ChipFlow(items: Anatomy.families(primary).map { ($0, 0) } + Anatomy.families(support).filter { !Anatomy.families(primary).contains($0) }.map { ($0, 1) })
            if !missed.isEmpty {
                Text("Pas fait aujourd'hui").sectionLabel().padding(.top, 4)
                ChipFlow(items: Anatomy.families(missed).map { ($0, 2) })
            }
        }
    }
}

/// Étiquettes qui passent à la ligne
struct ChipFlow: View {
    let items: [(String, Int)]
    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, it in
                Text(it.0)
                    .font(.caption.weight(.semibold))
                    .strikethrough(it.1 == 2)
                    .padding(.horizontal, 9).padding(.vertical, 5)
                    .background(Capsule().fill(it.1 == 0 ? Color(hex: 0xC8313F) : it.1 == 1 ? Color(hex: 0xF7C9D3) : Color(hex: 0xECECEA)))
                    .foregroundStyle(it.1 == 0 ? .white : it.1 == 1 ? Color(hex: 0x8A1A2B) : T.sub)
            }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > w && x > 0 { x = 0; y += line + spacing; line = 0 }
            x += s.width + spacing; line = max(line, s.height)
        }
        return CGSize(width: w, height: y + line)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, line: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > bounds.maxX && x > bounds.minX { x = bounds.minX; y += line + spacing; line = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing; line = max(line, s.height)
        }
    }
}

/// Muscles de la séance du jour (ouvert depuis la ligne « Muscles du jour »)
struct DayMusclesSheet: View {
    @Environment(Store.self) private var store
    let dayId: String
    let week: String
    var body: some View {
        let day = P.day(dayId)
        let d = store.draft(dayId, week)
        let exs = day.blocks(week).flatMap(\.ex).map { store.actual($0, d) }
        let m = Anatomy.muscles(exs)
        MusclesDetailSheet(title: L("Muscles du jour"), subtitle: day.titleL + " · " + L("Semaine \(week)"), primary: m.primary, support: m.support, cardio: Anatomy.cardio(exs))
    }
}

/// Ligne repliée « Muscles … › » : l'image ne s'affiche qu'au toucher
struct MusclesRow: View {
    @Environment(Store.self) private var store
    let title: String
    let primary: [String]
    let support: [String]
    var missed: [String] = []
    var cardio = false
    @State private var open = false
    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "figure.arms.open").font(.headline).foregroundStyle(T.accent)
                    .frame(width: 40, height: 40).background(Circle().fill(T.accentSoft))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(T.ink)
                    Text((Anatomy.families(primary) + (cardio ? [L("Cœur et poumons")] : [])).joined(separator: ", ")).font(.caption).foregroundStyle(T.sub).lineLimit(2)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(T.sub)
            }
            .padding(14).card()
        }
        .buttonStyle(.plain)
        .accessibilityHint("Affiche les muscles de face et de dos")
        .sheet(isPresented: $open) {
            MusclesDetailSheet(title: title, primary: primary, support: support, missed: missed, cardio: cardio)
                .environment(store).presentationDetents([.large])
        }
    }
}

/// Détail : face et dos, légende et étiquettes
struct MusclesDetailSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let title: String
    var subtitle: String? = nil
    let primary: [String]
    let support: [String]
    var missed: [String] = []
    var cardio = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let subtitle { Text(subtitle).sectionLabel() }
                    if !primary.isEmpty || !support.isEmpty {
                        MuscleBoard(primary: primary, support: support).frame(maxHeight: 420).frame(maxWidth: .infinity)
                        MuscleChips(primary: primary, support: support, missed: missed)
                    }
                    if cardio { CardioCard() }
                }
                .padding(16)
            }
            .background(T.bg)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fermer") { dismiss() } } }
        }
    }
}

/// Le vélo : du cardio, pas de prise de muscle. Cœur qui bat (≈ 72/min), poumons qui respirent (4 s) ;
/// immobile sous « Réduire les animations ». Deux calques : `cardio_base` (tout) et `cardio_coeur` (le cœur seul).
struct CardioCard: View {
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        VStack(spacing: 10) {
            TimelineView(.animation(paused: still)) { tl in
                let t = still ? 0 : tl.date.timeIntervalSinceReferenceDate
                let br = 0.06 * (0.5 - 0.5 * cos(2 * .pi * t / 4))
                let ph = (t * 1.2).truncatingRemainder(dividingBy: 1)
                let beat = 0.06 * max(exp(-pow((ph - 0.08) / 0.05, 2)), 0.6 * exp(-pow((ph - 0.25) / 0.05, 2)))
                ZStack {
                    Image("cardio_base").resizable().scaledToFit()
                    Image("cardio_coeur").resizable().scaledToFit().scaleEffect(1 + beat, anchor: UnitPoint(x: 0.6, y: 0.484))
                }
                .scaleEffect(x: 1 + br * 0.6, y: 1 + br, anchor: .bottom)
            }
            .frame(maxHeight: 260)
            .accessibilityHidden(true)
            HStack(spacing: 12) {
                Image(systemName: "heart.fill").font(.title2).foregroundStyle(T.accent)
                    .frame(width: 48, height: 48).background(Circle().fill(T.accentSoft))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Cardio : cœur et poumons").font(.headline).foregroundStyle(T.ink)
                    Text("Le vélo entretient l'endurance ; il ne fait pas prendre de muscle aux jambes.").font(.caption).foregroundStyle(T.sub)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14).card()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cardio-coeur-poumons")
    }
}

/// Fiche d'un exercice (ouverte depuis le coach) : animation, puis muscles de face et de dos
struct MuscleSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let ex: String
    var body: some View {
        let m = Anatomy.muscles([ex])
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if ExerciseAnimation.available(ex) {
                        ExerciseAnimation(ex: ex).frame(height: 200).frame(maxWidth: .infinity)
                    }
                    if Anatomy.cardio([ex]) { CardioCard() } else {
                        MuscleBoard(primary: m.primary, support: m.support).frame(maxHeight: 420).frame(maxWidth: .infinity)
                        MuscleChips(primary: m.primary, support: m.support)
                    }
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
    /// Séries automatiques : une répétition dessinée par répétition comptée, à partir de `origin`
    var period: Double? = nil
    var origin: Date? = nil
    static func available(_ ex: String) -> Bool { ["squat", "biceps", "devInc"].contains(ex) || AnimSpec.all[ex] != nil }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: paused)) { tl in
            Canvas { ctx, size in
                let t: Double = {
                    guard let period, let origin, period > 0 else { return tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Pose.cycle) }
                    return max(0, tl.date.timeIntervalSince(origin)).truncatingRemainder(dividingBy: period) * Pose.cycle / period
                }()
                // Cadre 240 × 220, plus une marge en haut pour les bras et les têtes levés
                let h = 220 + AnimEngine.top
                let k = min(size.width / 240, size.height / h)
                ctx.translateBy(x: (size.width - 240 * k) / 2, y: (size.height - h * k) / 2 + AnimEngine.top * k)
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
    /// Bras du fond, de profil (deux mains sur la même poignée)
    static let far = Color(hex: 0x5A5A62)
    /// Muscle travaillé du côté du fond (de profil) : rouge terne
    static let farHi = Color(hex: 0x9E3A4C)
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
        default: if let s = AnimSpec.all[ex] { AnimEngine.draw(s, t: t, in: &ctx) }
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
