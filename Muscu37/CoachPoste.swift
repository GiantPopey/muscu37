import SwiftUI

extension CoachEngine {
    /// Superset : les secondes pour aller à l'autre machine (en pause, la page de repos revient avec ses boutons)
    var changeDePoste: Bool { isRest && !free && !isPaused && step?.isSegment != true && step?.label == L("Change de poste") }
}

/// Un liquide qui balance d'un bord à l'autre, comme dans un verre (mouvement validé d'après la vidéo 34)
struct Liquide {
    /// Hauteur de la surface au repos, et instant
    var niveau: CGFloat, t: Double
    /// 0 : surface plate (« Réduire les animations »)
    var force: Double = 1
    static let periode = 1.5

    /// Surface à la position `u` (0 à gauche, 1 à droite) : elle bascule, et une bosse la traverse
    private func surface(_ u: Double, retard: Double) -> Double {
        let q = 2 * .pi / Self.periode * t - retard, a = 26 * (1 + 0.12 * sin(t * 0.9))
        return a * cos(q) * cos(.pi * u) - 9 * sin(q) * sin(.pi * u) - 4 * cos(2 * q + 0.6) * cos(2 * .pi * u)
    }
    /// Bord du devant et bord du fond : entre les deux, on voit le dessus du liquide
    func bords(_ u: Double) -> (haut: CGFloat, bas: CGFloat) {
        let devant = surface(u, retard: 0) + 4 * sin(.pi * u), fond = surface(u, retard: 0.55) - 5 * sin(.pi * u)
        return (niveau + CGFloat(min(devant, fond) * force), niveau + CGFloat(max(devant, fond) * force))
    }
}

struct FormeLiquide: Shape {
    enum Partie { case masse, dessus, ligne, reflet }
    var liquide: Liquide
    var partie: Partie
    func path(in r: CGRect) -> Path {
        var p = Path()
        let l = max(r.width, 1)
        if partie == .reflet {
            // Un reflet court suit la bosse, seulement quand le dessus est assez visible
            let c = 0.5 + 0.27 * cos(2 * .pi / Liquide.periode * liquide.t - 0.3), m = liquide.bords(c)
            guard m.bas - m.haut > 7 else { return p }
            for (i, u) in stride(from: c - 0.12, through: c + 0.12, by: 0.01).enumerated() {
                let b = liquide.bords(u), q = CGPoint(x: r.minX + l * CGFloat(u), y: b.haut * 0.55 + b.bas * 0.45)
                if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
            }
            return p
        }
        for (i, x) in stride(from: r.minX - 6, through: r.maxX + 6, by: 6).enumerated() {
            let b = liquide.bords(Double((x - r.minX) / l)), q = CGPoint(x: x, y: partie == .dessus ? b.haut : b.bas)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        if partie != .ligne {
            p.addLine(to: CGPoint(x: r.maxX + 6, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX - 6, y: r.maxY)); p.closeSubpath()
        }
        return p
    }
}

/// « Change de poste » : tout l'écran se vide comme un liquide pendant le décompte ; le toucher n'importe où le coupe et lance la série
struct ChangeDePosteView: View {
    @State private var engine = CoachEngine.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let suivant: Step
    let charge: Double?
    /// Le liquide couvre encore l'en-tête du coach : son texte passe en blanc
    static func plein(_ e: CoachEngine, _ now: Date) -> Bool { !ExerciseAnimation.figee && e.remaining(now) / max(e.restTotal, 1) > 0.9 }

    var body: some View {
        Button { Haptics.tap(); engine.advance() } label: {
            GeometryReader { g in
                TimelineView(.animation(minimumInterval: 1 / 60, paused: ExerciseAnimation.figee)) { tl in
                    let fige = ExerciseAnimation.figee
                    let reste = fige ? 14 : engine.remaining(tl.date), part = fige ? 0.47 : min(1, max(0, reste / max(engine.restTotal, 1)))
                    let t = fige || reduceMotion ? 0 : tl.date.timeIntervalSinceReferenceDate
                    // Pleine, la surface est juste au-dessus de l'écran ; vide, juste en dessous
                    let niveau = (g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom) * (1 - part) - 32 * part + 32 * (1 - part), n = "\(max(0, Int(reste.rounded(.up))))"
                    let liquide = Liquide(niveau: niveau, t: t, force: reduceMotion ? 0 : 1)
                    let masse = FormeLiquide(liquide: liquide, partie: .masse)
                    ZStack {
                        T.bg
                        FormeLiquide(liquide: liquide, partie: .dessus).fill(Color(hex: 0xEE8FA3))
                        FormeLiquide(liquide: liquide, partie: .reflet).stroke(.white.opacity(0.55), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        textes(n, g, T.ink, T.sub)
                        masse.fill(T.accent)
                        FormeLiquide(liquide: liquide, partie: .ligne).stroke(T.accentDark, lineWidth: 1.5)
                        // Les mêmes textes en blanc, là où il y a du liquide
                        textes(n, g, .white, .white.opacity(0.9)).mask(masse).accessibilityHidden(true)
                        carte.frame(maxHeight: .infinity, alignment: .bottom).padding(.horizontal, 16).padding(.bottom, g.safeAreaInsets.bottom + 62)
                    }
                }
                .ignoresSafeArea()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("passer")
    }

    private func textes(_ n: String, _ g: GeometryProxy, _ c: Color, _ c2: Color) -> some View {
        VStack(spacing: 0) {
            Text("Change de poste").font(.title2.weight(.heavy)).foregroundStyle(c)
            Text(n).font(.system(size: min(230, g.size.height * 0.27), weight: .heavy)).foregroundStyle(c)
                .lineLimit(1).fixedSize().accessibilityIdentifier("chrono")
            Text("secondes").font(.headline).foregroundStyle(c2)
            Spacer(minLength: 0)
            Text("Touche l'écran si tu es déjà prêt").font(.subheadline).foregroundStyle(c2)
        }
        .frame(maxWidth: .infinity)
        // Sous l'en-tête du coach
        .padding(.top, g.safeAreaInsets.top + 64).padding(.bottom, g.safeAreaInsets.bottom + 22)
    }

    /// Où aller et quoi préparer
    private var carte: some View {
        HStack(spacing: 4) {
            if ExerciseAnimation.available(suivant.ex) { ExerciseAnimation(ex: suivant.ex).frame(width: 150, height: 165) }
            VStack(alignment: .leading, spacing: 3) {
                Text("Ensuite").font(.footnote.weight(.bold)).foregroundStyle(T.accent)
                Text(P.name(suivant.ex)).font(.title3.weight(.heavy)).foregroundStyle(T.ink).multilineTextAlignment(.leading).lineLimit(3).minimumScaleFactor(0.7)
                HStack(spacing: 8) {
                    if let charge, charge > 0 {
                        Text(nf(charge) + " kg").font(.headline.weight(.heavy).monospacedDigit()).foregroundStyle(T.ink).fixedSize()
                            .padding(.horizontal, 13).frame(height: 36).background(Capsule().fill(T.bg))
                    }
                    Text(suivant.reps.map { String(localized: "\($0) rép.") } ?? suivant.court ?? suivant.label).font(.subheadline.weight(.semibold)).foregroundStyle(T.sub)
                        .lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.leading)
                }
                .padding(.top, 8)
                if let c = suivant.cote { CotePastille(cote: c, taille: 13).padding(.top, 4) }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(T.card))
    }
}
