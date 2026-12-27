import SwiftUI

/// Nouveau niveau : le rouge de la page est aspiré, puis remplit le chiffre comme un verre
@MainActor
struct Tourbillon {
    static let fin = 3.4
    let taille: CGSize
    private let chiffre: Path, cadre: CGRect
    private struct Goutte { let a, d, s, k: Double }
    private let gouttes: [Goutte]
    private struct Eclat { let x, vx, vy, r: Double }
    private let eclats: [Eclat]

    init(_ texte: String, taille s: CGSize) {
        taille = s
        let c = Chiffres.trace(texte, taille: Chiffres.taille(texte, largeur: s.width))
        chiffre = Path(c); cadre = c.boundingBoxOfPath
        var h = Hasard(11)
        gouttes = (0..<200).map { _ in Goutte(a: h.n(0, 6.28), d: h.n(0.25, 1.2), s: h.n(10, 34), k: h.n()) }
        let l = Double(c.boundingBoxOfPath.width)
        eclats = (0..<40).map { _ in
            let a = -h.n(0, .pi), v = h.n(190, 520)
            return Eclat(x: h.n(-l / 2, l / 2), vx: cos(a) * v, vy: sin(a) * v, r: h.n(4, 13))
        }
    }

    func dessiner(_ ctx: GraphicsContext, _ t: Double) {
        let c = CGPoint(x: taille.width / 2, y: taille.height * 0.42), diag = Double(hypot(taille.width, taille.height))
        ctx.fill(Path(CGRect(origin: .zero, size: taille)), with: .color(T.bg))
        if t < 1.7 { tourne(ctx, t, c, diag) }
        let f = t - 0.95
        guard f > 0 else { return }
        remplit(ctx, t, f, c)
        // Plein : un dernier sursaut fait sauter des gouttes
        let b = t - 2.1
        guard b > 0, b < 1.3 else { return }
        var g = ctx
        g.opacity = 1 - Courbe.seg(b, 0.8, 1.3)
        for e in eclats {
            let x: Double = Double(c.x) + e.x + e.vx * b, y: Double = Double(c.y + cadre.minY) + e.vy * b + 520 * b * b
            g.rond(CGPoint(x: x, y: y), CGFloat(e.r * (1 - b * 0.4)), .color(T.accent))
        }
    }

    /// La page se vide vers le centre, en tournant
    private func tourne(_ ctx: GraphicsContext, _ t: Double, _ c: CGPoint, _ diag: Double) {
        let vide = Courbe.sort(Courbe.seg(t, 0.05, 0.75))
        var p = Path()
        if vide < 1 {
            for i in 0...60 {
                let a = Double(i) / 60 * 2 * .pi
                let ride: Double = 48 * sin(a * 5 + t * 16) * vide * (1 - vide)
                let r: Double = max(0, diag * 0.66 * (1 - vide) + ride)
                let q = CGPoint(x: Double(c.x) + cos(a) * r, y: Double(c.y) + sin(a) * r)
                if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
            }
            p.closeSubpath()
        }
        for g in gouttes {
            let u = Courbe.seg(t, 0.1 + g.k * 0.45, 0.85 + g.k * 0.75)
            guard u > 0, u < 1 else { continue }
            let taille0 = g.s * (1 - Courbe.entre(u) * 0.75)
            // Une goutte et sa traîne
            for j in 0..<4 {
                let v = max(0, u - Double(j) * 0.02), e = Courbe.entre(v)
                let r: Double = g.d * Double(taille.height) * 0.55 * (1 - e) + 6 * e
                let a: Double = g.a + e * 7 + v * 1.4, s: Double = taille0 * (1 - Double(j) * 0.2)
                let x: Double = Double(c.x) + cos(a) * r - s, y: Double = Double(c.y) + sin(a) * r - s
                p.addEllipse(in: CGRect(x: x, y: y, width: 2 * s, height: 2 * s))
            }
        }
        ctx.fill(p, with: .color(T.accent))
    }

    private func remplit(_ ctx: GraphicsContext, _ t: Double, _ f: Double, _ c: CGPoint) {
        let sursaut = t > 2.1 ? 0.05 * exp(-5 * (t - 2.1)) * sin((t - 2.1) * 22) : 0
        let z = 0.6 + 0.4 * Courbe.ressort(f, 9, 5) + sursaut
        var g = ctx
        g.translateBy(x: c.x, y: c.y)
        g.scaleBy(x: z, y: z)
        g.opacity = Courbe.seg(f, 0, 0.2)
        g.fill(chiffre, with: .color(Color(hex: 0xDEDEDA)))
        g.clip(to: chiffre)
        let plein = Courbe.sort(Courbe.seg(f, 0, 1.15)), houle = 22 * exp(-1.1 * f) + 4
        let y0 = Double(cadre.maxY) - plein * Double(cadre.height) - (plein > 0.99 ? 34 : 0)
        var eau = Path()
        eau.move(to: CGPoint(x: cadre.minX - 4, y: cadre.maxY + 4))
        for x in stride(from: Double(cadre.minX) - 4, through: Double(cadre.maxX) + 8, by: 6) {
            let grande: Double = houle * sin(x / 38 + t * 7), petite: Double = houle * 0.5 * sin(x / 17 - t * 9)
            eau.addLine(to: CGPoint(x: x, y: y0 + grande + petite))
        }
        eau.addLine(to: CGPoint(x: cadre.maxX + 8, y: cadre.maxY + 4))
        eau.closeSubpath()
        g.fill(eau, with: .color(T.accent))
        // Bulles
        for i in 0..<16 {
            let u = (t * 0.45 + Double(i) * 0.137).truncatingRemainder(dividingBy: 1), x = (Double(i) * 0.618).truncatingRemainder(dividingBy: 1)
            let bx: Double = Double(cadre.minX) + x * Double(cadre.width) + 6 * sin(t * 4 + Double(i))
            let q = CGPoint(x: bx, y: Double(cadre.maxY) - u * Double(cadre.height))
            if Double(q.y) > y0 + 12 { g.rond(q, CGFloat(2 + i % 4), .color(.white.opacity(0.25))) }
        }
    }
}
