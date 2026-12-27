import SwiftUI

/// Nouveau rang : l'ancien niveau se fissure et explose, le nouveau sort en or sous une pluie de disques
@MainActor
final class Demolition {
    /// Instant de l'explosion ; puis le chiffre monte et laisse la place au personnage
    static let boum = 1.55
    static let montee = boum + 1.7
    static let fin = 7.0
    let taille: CGSize
    private let ancien: Path, nouveau: Path, cadre: CGRect
    private struct Morceau { let forme: Path, bord: Path; let x, y, vx, vy, w, z, k: Double }
    private var morceaux: [Morceau] = []
    private struct Papier { let a, v, s, w: Double; let c: Color }
    private var papiers: [Papier] = []
    private struct Disque { var x, y, vx, vy, a, w: Double; let r: Double; let c: (Color, Color, Color) }
    private var disques: [Disque] = []
    private var simule = 0.0
    private static let couleurs: [(Color, Color, Color)] = [
        (Color(hex: 0xF0476A), Color(hex: 0xA3112F), Color(hex: 0xFFD0D9)), (Color(hex: 0x4D8DF0), Color(hex: 0x1D4FA0), Color(hex: 0xCFE0FF)),
        (Color(hex: 0xFFD54A), Color(hex: 0xB8860B), Color(hex: 0xFFF1B8)), (Color(hex: 0x3FBF74), Color(hex: 0x1F7A44), Color(hex: 0xCFF5DC)),
        (Color(hex: 0x55555C), Color(hex: 0x1A1A1D), Color(hex: 0x8A8A92))
    ]

    init(de a: String, a n: String, taille s: CGSize) {
        taille = s
        let vieux = Chiffres.trace(a, taille: Chiffres.taille(a, largeur: s.width)), neuf = Chiffres.trace(n, taille: Chiffres.taille(n, largeur: s.width))
        ancien = Path(vieux); nouveau = Path(neuf); cadre = neuf.boundingBoxOfPath
        var h = Hasard(23)
        // Grille un peu tordue, coupée en triangles ; chaque triangle garde son morceau de chiffre
        let b = vieux.boundingBoxOfPath, nx = 10, ny = 8
        var pts: [[CGPoint]] = []
        for j in 0...ny {
            var rang: [CGPoint] = []
            for i in 0...nx {
                let di: Double = i % nx == 0 ? 0 : h.n(-0.4, 0.4), dj: Double = j % ny == 0 ? 0 : h.n(-0.4, 0.4)
                let u = CGFloat((Double(i) + di) / Double(nx)), v = CGFloat((Double(j) + dj) / Double(ny))
                rang.append(CGPoint(x: b.minX + b.width * u, y: b.minY + b.height * v))
            }
            pts.append(rang)
        }
        for j in 0..<ny {
            for i in 0..<nx {
                let hg = pts[j][i], hd = pts[j][i + 1], bg = pts[j + 1][i], bd = pts[j + 1][i + 1]
                casser(vieux, hg, hd, bg, &h)
                casser(vieux, hd, bd, bg, &h)
            }
        }
        let teintes = [T.accent, Color(hex: 0xFFD54A), .white, Color(hex: 0xFF8FA4)]
        papiers = (0..<110).map { i in Papier(a: h.n(0, 6.28), v: h.n(260, 960), s: h.n(5, 13), w: h.n(0, 12), c: teintes[i % 4]) }
        disques = (0..<18).map { i in
            Disque(x: h.n(20, Double(s.width) - 20), y: -60 - h.n(0, Double(s.height)), vx: h.n(-45, 45), vy: h.n(120, 280), a: h.n(0, 6), w: h.n(-4.5, 4.5), r: h.n(17, 38), c: Self.couleurs[i % 5])
        }
    }

    private func casser(_ chiffre: CGPath, _ p: CGPoint, _ q: CGPoint, _ r: CGPoint, _ h: inout Hasard) {
        let tri = CGMutablePath()
        tri.addLines(between: [p, q, r])
        tri.closeSubpath()
        let m = chiffre.intersection(tri)
        guard !m.isEmpty else { return }
        let x = Double(p.x + q.x + r.x) / 3, y = Double(p.y + q.y + r.y) / 3
        let l = max(1, hypot(x, y)), v = h.n(230, 750)
        let vx = x / l * v + h.n(-80, 80), vy = y / l * v - h.n(0, 160)
        morceaux.append(Morceau(forme: Path(m).offsetBy(dx: -x, dy: -y), bord: Path(tri), x: x, y: y, vx: vx, vy: vy, w: h.n(-7.5, 7.5), z: h.n(-0.4, 2), k: h.n()))
    }

    func dessiner(_ ctx: GraphicsContext, _ t: Double) {
        let k = t - Self.boum, page = Path(CGRect(origin: .zero, size: taille).insetBy(dx: -60, dy: -60))
        ctx.fill(page, with: .color(T.accent))
        ctx.fill(page, with: .color(T.ink.opacity(Courbe.seg(t, 0, 0.5))))
        var g = ctx
        // L'écran tremble de plus en plus, puis d'un coup
        let force = k < 0 ? 10 * Courbe.entre(Courbe.seg(t, 0.3, Self.boum)) : 30 * exp(-3.6 * k)
        g.translateBy(x: force * sin(t * 97), y: force * cos(t * 83))
        let c = CGPoint(x: taille.width / 2, y: taille.height * 0.42)
        if k < 0 { fissures(g, t, c); return }
        rayons(g, k, c)
        for i in 0..<3 {
            let q = Courbe.seg(k, Double(i) * 0.12, 0.8 + Double(i) * 0.12)
            guard q > 0, q < 1 else { continue }
            let r = Courbe.sort(q) * Double(taille.height) * 0.75
            g.stroke(Path(ellipseIn: CGRect(x: Double(c.x) - r, y: Double(c.y) - r, width: 2 * r, height: 2 * r)),
                     with: .color((i == 1 ? Color(hex: 0xFFD54A) : .white).opacity(1 - q)), lineWidth: 26 * (1 - q))
        }
        confettis(g, k, c)
        or(g, k, c)
        pluie(g, k)
        for m in morceaux where k < 1.5 {
            let z = 1 + m.z * k * 1.6
            guard z > 0.05 else { continue }
            var e = g
            let ex: Double = Double(c.x) + m.x + m.vx * k * z, ey: Double = Double(c.y) + m.y + m.vy * k * z + 720 * k * k
            e.translateBy(x: ex, y: ey)
            e.rotate(by: .radians(m.w * k))
            e.scaleBy(x: z * cos(m.w * k * 0.7), y: z)
            e.fill(m.forme, with: .color(.white))
        }
        if k < 0.28 { g.fill(page, with: .color(.white.opacity(1 - k / 0.28))) }
    }

    private func fissures(_ ctx: GraphicsContext, _ t: Double, _ c: CGPoint) {
        var g = ctx
        let z = 1 + 0.1 * Courbe.entre(Courbe.seg(t, 0.2, Self.boum))
        g.translateBy(x: c.x, y: c.y)
        g.scaleBy(x: z, y: z)
        var lueur = g
        lueur.addFilter(.shadow(color: Color(hex: 0xFF3B5F), radius: 6 + 34 * Courbe.entre(Courbe.seg(t, 0.4, Self.boum))))
        lueur.fill(ancien, with: .color(.white))
        g.clip(to: ancien)
        let avance = Courbe.seg(t, 0.45, Self.boum - 0.1)
        for (teinte, l) in [(Color(hex: 0xFFB000), 7.0), (T.accent, 3.2), (Color(hex: 0x3A0008), 1.2)] {
            for m in morceaux {
                let q = min(1, max(0, avance * 1.5 - m.k * 0.5))
                if q > 0 { g.stroke(m.bord, with: .color(teinte.opacity(q)), style: StrokeStyle(lineWidth: l * (0.4 + q), lineJoin: .round)) }
            }
        }
    }

    private func rayons(_ ctx: GraphicsContext, _ k: Double, _ c: CGPoint) {
        var g = ctx
        g.translateBy(x: c.x, y: c.y)
        let l = taille.height * 0.8, force = 0.75 * Courbe.sort(Courbe.seg(k, 0, 0.5))
        for i in 0..<18 {
            var r = g
            r.rotate(by: .radians(Double(i) * 2 * .pi / 18 + k * 0.35))
            let p = Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: l, y: -l * 0.094)); $0.addLine(to: CGPoint(x: l, y: l * 0.094)); $0.closeSubpath() }
            let teinte = i % 2 == 0 ? T.accent : Color(hex: 0xFFB000)
            r.fill(p, with: .linearGradient(Gradient(colors: [teinte.opacity(force), teinte.opacity(0)]), startPoint: .zero, endPoint: CGPoint(x: l, y: 0)))
        }
        let halo = Gradient(stops: [.init(color: Color(hex: 0xFFF3C4), location: 0), .init(color: Color(hex: 0xFFB000, alpha: 0.6), location: 0.35), .init(color: Color(hex: 0xFFB000, alpha: 0), location: 1)])
        g.opacity = 0.55 + 0.45 * exp(-3 * k)
        g.rond(.zero, taille.width, .radialGradient(halo, center: .zero, startRadius: 0, endRadius: taille.width * 0.75))
    }

    private func confettis(_ ctx: GraphicsContext, _ k: Double, _ c: CGPoint) {
        for p in papiers {
            let u = min(k, 3.4), d = (1 - exp(-2.6 * u)) / 2.6
            let y = Double(c.y) + sin(p.a) * p.v * d + 82 * u * u
            guard k < 3.4, y < Double(taille.height) + 20 else { continue }
            var g = ctx
            let x: Double = Double(c.x) + cos(p.a) * p.v * d + 18 * sin(u * 4 + p.w)
            g.translateBy(x: x, y: y)
            g.rotate(by: .radians(p.w + u * p.w * 0.6))
            g.scaleBy(x: 1, y: cos(u * p.w))
            g.fill(Path(CGRect(x: -p.s / 2, y: -p.s / 3, width: p.s, height: p.s * 0.66)), with: .color(p.c))
        }
    }

    /// Le nouveau niveau, en or, avec un reflet qui passe
    private func or(_ ctx: GraphicsContext, _ k: Double, _ c: CGPoint) {
        let f = k - 0.12
        guard f > 0 else { return }
        let m = Courbe.sort(Courbe.seg(k, Self.montee - Self.boum, Self.montee - Self.boum + 0.5))
        let arrivee: Double = 0.05 + 0.95 * Courbe.ressort(f, 11, 5.5), pouls: Double = 1 + 0.018 * sin(k * 5)
        let z: Double = arrivee * pouls * (1 - 0.6 * m)
        var g = ctx
        g.translateBy(x: c.x, y: c.y - taille.height * 0.29 * m)
        g.scaleBy(x: z, y: z)
        g.rotate(by: .radians(-0.25 * exp(-6 * f)))
        for i in stride(from: 9, to: 0, by: -1) { g.fill(nouveau.offsetBy(dx: CGFloat(i) * 0.7, dy: CGFloat(i) * 1.5), with: .color(Color(hex: 0x7A4A00))) }
        let metal = Gradient(stops: [.init(color: Color(hex: 0xFFF6CF), location: 0), .init(color: Color(hex: 0xFFD54A), location: 0.45), .init(color: Color(hex: 0xE3A21A), location: 0.55), .init(color: Color(hex: 0xFFE48A), location: 1)])
        g.fill(nouveau, with: .linearGradient(metal, startPoint: CGPoint(x: 0, y: cadre.minY), endPoint: CGPoint(x: 0, y: cadre.maxY)))
        g.clip(to: nouveau)
        let x = CGFloat((k * 0.55).truncatingRemainder(dividingBy: 1.6)) * 2 * taille.width - taille.width
        g.fill(Path(cadre), with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(0.9), .white.opacity(0)]), startPoint: CGPoint(x: x - 50, y: 0), endPoint: CGPoint(x: x + 50, y: 40)))
    }

    private func pluie(_ ctx: GraphicsContext, _ k: Double) {
        // Revenu après une longue absence : on ne rejoue pas tout ce temps
        let but = min(k, Self.fin) - 0.35
        while simule < but { avancer(1 / 90); simule += 1 / 90 }
        for d in disques where d.y > -60 {
            var g = ctx
            g.translateBy(x: d.x, y: d.y)
            g.rotate(by: .radians(d.a))
            let r = CGFloat(d.r)
            g.rond(.zero, r, .radialGradient(Gradient(colors: [d.c.0, d.c.1]), center: CGPoint(x: -r * 0.3, y: -r * 0.4), startRadius: 1, endRadius: r))
            g.stroke(Path(ellipseIn: CGRect(x: -r * 0.78, y: -r * 0.78, width: r * 1.56, height: r * 1.56)), with: .color(d.c.2), lineWidth: r * 0.09)
            for i in 0..<3 { let a = Double(i) * 2.094; g.rond(CGPoint(x: cos(a) * d.r * 0.5, y: sin(a) * d.r * 0.5), r * 0.13, .color(.black.opacity(0.25))) }
            g.rond(.zero, r * 0.17, .color(T.ink))
        }
    }

    /// Chute, rebonds et empilement au-dessus du bouton
    private func avancer(_ dt: Double) {
        let sol = Double(taille.height) - 108, l = Double(taille.width)
        for i in disques.indices {
            disques[i].vy += 1500 * dt
            disques[i].x += disques[i].vx * dt; disques[i].y += disques[i].vy * dt; disques[i].a += disques[i].w * dt
            let r = disques[i].r
            if disques[i].y > sol - r {
                disques[i].y = sol - r
                if disques[i].vy > 60 { disques[i].vy *= -0.42; disques[i].vx *= 0.8 } else { disques[i].vy = 0 }
                disques[i].w = disques[i].vx / r
            }
            if disques[i].x < r || disques[i].x > l - r { disques[i].vx *= -0.7; disques[i].x = min(max(disques[i].x, r), l - r) }
        }
        for _ in 0..<3 {
            for i in disques.indices { for j in disques.indices where j > i {
                let dx = disques[j].x - disques[i].x, dy = disques[j].y - disques[i].y, d = max(0.01, hypot(dx, dy)), m = disques[i].r + disques[j].r - d
                guard m > 0 else { continue }
                let ux = dx / d, uy = dy / d, v = (disques[j].vx - disques[i].vx) * ux + (disques[j].vy - disques[i].vy) * uy
                disques[i].x -= ux * m / 2; disques[i].y -= uy * m / 2; disques[j].x += ux * m / 2; disques[j].y += uy * m / 2
                if v < 0 {
                    disques[i].vx += ux * v * 0.65; disques[i].vy += uy * v * 0.65
                    disques[j].vx -= ux * v * 0.65; disques[j].vy -= uy * v * 0.65
                }
            } }
        }
        for i in disques.indices { disques[i].y = min(disques[i].y, sol - disques[i].r); disques[i].x = min(max(disques[i].x, disques[i].r), l - disques[i].r) }
    }
}
