import SwiftUI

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

/// L'écran se vide comme un liquide pendant un décompte ; `textes` est dessiné en foncé, puis en blanc là où il y a du liquide
struct FondLiquide<Textes: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Secondes qui restent, et durée totale
    let reste: (Date) -> Double
    let total: Double
    /// Décompte suspendu : le liquide ne bouge plus
    var arrete = false
    @ViewBuilder let textes: (_ secondes: Int, _ encre: Color, _ discret: Color) -> Textes

    var body: some View {
        GeometryReader { g in
            let marges = g.safeAreaInsets, h = g.size.height + marges.top + marges.bottom
            TimelineView(.animation(minimumInterval: 1 / 60, paused: arrete || ExerciseAnimation.figee)) { tl in
                let r = reste(tl.date), part = CGFloat(min(1, max(0, r / max(total, 1)))), n = max(0, Int(r.rounded(.up)))
                let t = ExerciseAnimation.figee || reduceMotion ? 0 : tl.date.timeIntervalSinceReferenceDate
                // Pleine, la surface est juste au-dessus de l'écran ; vide, juste en dessous
                NiveauLiquide(niveau: h * (1 - part) - 32 * part + 32 * (1 - part), t: t, force: reduceMotion ? 0 : 1) { encre in
                    textes(n, encre, encre == .white ? .white.opacity(0.9) : T.sub).padding(.top, marges.top).padding(.bottom, marges.bottom)
                }
            }
            .ignoresSafeArea()
        }
    }
}

/// Le liquide arrivé à une hauteur ; `textes` est dessiné en foncé, puis en blanc là où il y a du liquide
struct NiveauLiquide<Textes: View>: View {
    let niveau: CGFloat, t: Double, force: Double
    @ViewBuilder let textes: (_ encre: Color) -> Textes

    var body: some View {
        let liquide = Liquide(niveau: niveau, t: t, force: force), masse = FormeLiquide(liquide: liquide, partie: .masse)
        ZStack {
            T.bg
            FormeLiquide(liquide: liquide, partie: .dessus).fill(Color(hex: 0xEE8FA3))
            FormeLiquide(liquide: liquide, partie: .reflet).stroke(.white.opacity(0.55), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            textes(T.ink)
            masse.fill(T.accent)
            FormeLiquide(liquide: liquide, partie: .ligne).stroke(T.accentDark, lineWidth: 1.5)
            textes(.white).mask(masse).accessibilityHidden(true)
        }
    }
}
