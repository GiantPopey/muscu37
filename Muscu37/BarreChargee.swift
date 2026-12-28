import SwiftUI

/// Fin de séance : les disques claquent sur la barre, elle est soulevée, la flamme gagne un jour, et elle retombe.
/// Tout dépend de `t`, le temps écoulé depuis le total des XP : la même image à chaque fois, donc testable.
enum BarreChargee {
    static let arrivee = 0.45
    /// Les trois paires de disques, de l'intérieur vers l'extérieur
    static let disques = [0.90, 1.15, 1.40]
    static let leve = 1.65
    /// La flamme change de jour en haut du mouvement
    static let jour = leve + 0.25
    static let chute = leve + 0.55
    static let fin = chute + 1.4
    static let hauteur: CGFloat = 170
    private static let plaques: [(x: CGFloat, l: CGFloat, h: CGFloat, c: UInt32)] = [(76, 26, 150, 0xF2B705), (48, 24, 126, 0x1D63B8), (24, 20, 96, 0x1F8F4A)]

    /// Tremblement de l'écran à chaque choc
    static func secousse(_ t: Double, barre: Bool) -> CGFloat {
        let chocs: [(Double, Double)] = !barre ? [(0, 9), (0.61, 8)] : [(0, 9), (arrivee + 0.2, 4), (disques[0], 7), (disques[1], 8), (disques[2], 10), (chute, 13)]
        var q = 0.0
        for (quand, force) in chocs where t > quand {
            let u = t - quand
            q += force * exp(-11 * u) * sin(70 * u)
        }
        return CGFloat(q)
    }

    /// Un texte qui claque : il arrive grand, puis rebondit à peine
    static func claque(_ u: Double, de grand: Double = 1.9) -> CGFloat {
        guard u >= 0 else { return CGFloat(grand) }
        if u < 0.16 {
            let k = u / 0.16
            return CGFloat(grand + (1 - grand) * k * k)
        }
        return CGFloat(1 + 0.06 * exp(-8 * (u - 0.16)) * cos(26 * (u - 0.16)))
    }

    /// Dessin dans un repère de 393 pt de large, la barre à la hauteur 100
    static func dessiner(_ page: GraphicsContext, largeur: CGFloat, t: Double, jours: Int, avant: Int) {
        var g = page
        g.scaleBy(x: largeur / 393, y: largeur / 393)
        etincelles(g, t)
        let pose = Courbe.seg(t, arrivee, arrivee + 0.2)
        guard pose > 0 else { return }
        // Épaulé-jeté : la barre monte, puis retombe et rebondit
        let u = t - leve
        var y = 0.0, angle = 0.0
        if u > 0, u < 0.55 {
            y = -78 * sin(Double.pi * pow(u / 0.55, 0.8))
            angle = 2 * sin(u * 22) * (1 - u / 0.55)
        } else if u >= 0.55 {
            let w = u - 0.55
            y = -14 * exp(-7 * w) * abs(sin(w * 16))
        }
        g.translateBy(x: 196.5, y: 100 + y)
        g.rotate(by: .degrees(angle))
        g.translateBy(x: -196.5, y: -100)

        var tige = g
        tige.translateBy(x: 0, y: (1 - pose) * -340)
        tige.fill(Path(roundedRect: CGRect(x: 8, y: 94, width: 377, height: 12), cornerRadius: 6), with: .color(Color(hex: 0xC4C4C8)))
        for x in [104.0, 281.0] { tige.fill(Path(roundedRect: CGRect(x: x, y: 88, width: 8, height: 24), cornerRadius: 3), with: .color(Color(hex: 0x8E8E93))) }
        for (i, p) in plaques.enumerated() {
            let k = Courbe.seg(t, disques[i] - 0.22, disques[i])
            guard k > 0 else { continue }
            let loin = CGFloat((1 - k * k) * 190)
            plaque(g, x: p.x - loin, p.l, p.h, p.c)
            plaque(g, x: 393 - p.x - p.l + loin, p.l, p.h, p.c)
        }
        compteur(g, t, jours: jours, avant: avant)
    }

    private static func plaque(_ g: GraphicsContext, x: CGFloat, _ l: CGFloat, _ h: CGFloat, _ c: UInt32) {
        g.fill(Path(roundedRect: CGRect(x: x, y: 100 - h / 2, width: l, height: h), cornerRadius: 7), with: .color(Color(hex: c)))
        g.fill(Path(roundedRect: CGRect(x: x + l * 0.28, y: 109 - h / 2, width: l * 0.16, height: h - 18), cornerRadius: 2), with: .color(.white.opacity(0.28)))
    }

    private static func compteur(_ page: GraphicsContext, _ t: Double, jours: Int, avant: Int) {
        var g = page
        let e = claque(t - arrivee, de: 2.6)
        g.translateBy(x: 196.5, y: 100)
        g.scaleBy(x: e, y: e)
        g.translateBy(x: -196.5, y: -100)
        g.fill(Path(roundedRect: CGRect(x: 118, y: 52, width: 157, height: 96), cornerRadius: 24, style: .continuous), with: .color(T.ink))
        var flamme = g.resolve(Image(systemName: "flame.fill"))
        flamme.shading = .color(Color(hex: 0xFF7A1A))
        g.draw(flamme, in: CGRect(x: 134, y: 63, width: 42, height: 50))
        let n = t >= jour ? jours : avant, large = n >= 100 ? 38.0 : 54.0
        var chiffre = g
        let gonfle = t >= jour ? 1 + 0.4 * exp(-8 * (t - jour)) : 1
        chiffre.translateBy(x: 222, y: 90)
        chiffre.scaleBy(x: gonfle, y: gonfle)
        chiffre.draw(Text(verbatim: "\(n)").font(.system(size: large, weight: .heavy)).foregroundStyle(.white), at: .zero)
        g.draw(Text(n > 1 ? L("jours de flamme") : L("jour de flamme")).font(.system(size: 14, weight: .bold)).foregroundStyle(.white), at: CGPoint(x: 196.5, y: 132))
    }

    private static func etincelles(_ g: GraphicsContext, _ t: Double) {
        for (i, quand) in disques.enumerated() {
            let x = CGFloat(84 - i * 26)
            gerbe(g, t - quand, CGPoint(x: x, y: 100), .white, 0.45, graine: UInt64(11 + i))
            gerbe(g, t - quand, CGPoint(x: 393 - x, y: 100), .white, 0.45, graine: UInt64(21 + i))
        }
        gerbe(g, t - jour, CGPoint(x: 220, y: 30), Color(hex: 0xFFD36B), 1, graine: 7)
        gerbe(g, t - chute, CGPoint(x: 196, y: 172), .white, 1.3, graine: 8)
        onde(g, t - chute, CGPoint(x: 196, y: 152), 260)
    }

    private static func gerbe(_ page: GraphicsContext, _ u: Double, _ c: CGPoint, _ couleur: Color, _ portee: Double, graine: UInt64) {
        guard u >= 0, u < 0.75 else { return }
        var g = page, h = Hasard(graine)
        g.opacity = 1 - u / 0.75
        for _ in 0..<28 {
            let a = h.n(0, 6.283), v = h.n(140, 470), r = h.n(2, 6) * (1 - u * 0.6)
            let d = v * (1 - exp(-4 * u)) / 2.6 * portee
            g.rond(CGPoint(x: c.x + cos(a) * d * 1.5, y: c.y + sin(a) * d + 90 * u * u), r, .color(couleur))
        }
    }

    /// Cercle de choc qui s'élargit et s'efface
    static func onde(_ page: GraphicsContext, _ temps: Double, _ c: CGPoint, _ rayon: Double) {
        let u = temps / 0.55
        guard u >= 0, u < 1 else { return }
        var g = page
        g.opacity = (1 - u) * 0.8
        let r = 30 + rayon * Courbe.sort(u)
        g.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(.white), lineWidth: 16 * (1 - u) + 1)
    }
}
