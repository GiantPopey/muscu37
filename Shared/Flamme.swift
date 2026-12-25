import SwiftUI

/// Flamme de série dessinée : forme validée (ligne 1, colonne 4 de la planche de référence), trois couches
/// (contour, milieu, cœur), 18 paliers de couleurs et 4 états. Seules les pointes bougent ; la base reste fixe.
/// Les coordonnées viennent de la page de vérification (repère 390 × 510, base de la flamme en y = 471).
struct FlammePalier {
    var o: [Color]       // contour, du bas vers le haut
    var m: [Color]       // milieu
    var k: Color         // cœur
    var braises = false
    var vole = false
    var etincelles = false
    var halo = false
}

enum FlammeEtat { case normale, halo, faible, glace, braise, eteinte }

private func hx(_ v: UInt32) -> Color {
    Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
}

enum Flamme {
    /// 18 paliers de 21 jours (le 18e = légendaire, 364 jours et plus)
    static let paliers: [FlammePalier] = {
        let t: [([UInt32], [UInt32], UInt32)] = [
            ([0xE2301A, 0xF0501A], [0xFF8C1A], 0xFFC83A),                     // orange
            ([0xA80F1C, 0xCC1F1F], [0xEE4A2C], 0xFF9C66),                     // rouge
            ([0x0B3FB8, 0x1E63E6], [0x3D9BFF], 0xC4EDFF),                     // bleu
            ([0x4A169C, 0x6A2BD0], [0x9B5CFF], 0xE8D2FF),                     // violet
            ([0x0B4FD6, 0x6A2BD0], [0x4F86FF, 0xB07CFF], 0xEADDFF),           // bleu et violet
            ([0xB3121F, 0xD7261E], [0xFF8A1A], 0xFFE066),                     // or et rouge
            ([0x0A7B5A, 0x0B5FD6], [0x16B39A, 0x4FA3FF], 0xC8F6FF),           // vert et bleu
            ([0x6A1AA8, 0xC42A86], [0xE85AB0, 0xB47CFF], 0xFFD6EE),           // rose et violet
            ([0x5B1FB8, 0xC0183F], [0xFF6A1A, 0xFFA820], 0xFFE680),           // or, rouge et violet
            ([0x0B4FD6, 0x7A3BE0], [0xB067FF, 0xFF7AC8], 0xFFD6F0),           // bleu, violet et rose
            ([0x1E9E5A, 0xC8183A], [0xFFB000], 0xFFF0A0),                     // vert, or et rouge
            ([0x5B1FB8, 0x0B4FD6], [0x22D3C5], 0xD6FFFB),                     // turquoise, bleu et violet
            ([0xC42A86, 0xE0509E], [0xFFC23D], 0xFFF8EA),                     // rose, or et blanc
            ([0x3D0F8F, 0xB3121F], [0xE8261A, 0xFF7A1A], 0xFFD23F),           // violet, rouge et or
            ([0x0B4FD6, 0x129C86], [0x2FD08A], 0xFFE066),                     // bleu, vert et or
            ([0x0B4FD6, 0x7A3BE0, 0xD02A8A], [0xFF4D5E], 0xFFD3DA),           // quatre couleurs
            ([0x7A1FB8, 0x0B4FD6, 0x16B39A], [0xFF5A1A, 0xFFD23F], 0xFFF3C4), // cinq couleurs
            ([0x7A1FB8, 0x0B4FD6, 0x16B39A, 0xFFB800, 0xFF5A1A, 0xD7193F], [0xFF8A1A, 0xFF4D8A], 0xFFF6D6) // légendaire
        ]
        return t.enumerated().map { i, c in
            FlammePalier(o: c.0.map(hx), m: c.1.map(hx), k: hx(c.2), braises: i >= 6, vole: i >= 8, etincelles: i >= 15, halo: i == 17)
        }
    }()
    static let glace = FlammePalier(o: [hx(0x2D6FD1), hx(0x5FA8F0)], m: [hx(0x9FD6FF)], k: hx(0xEAF8FF))
    static let or1 = hx(0xFFB21F), or2 = hx(0xFFE27A), rayon1 = hx(0xFFC531), rayon2 = hx(0xFFE98A)

    // MARK: Forme

    /// Langues : axe de la pointe vers la base, largeur d'influence, amplitude, phase
    struct Langue { var axe: [CGPoint]; var s: CGFloat; var a: CGFloat; var ph: Double }
    static let langues: [Langue] = [
        Langue(axe: [(158, 56), (145, 110), (150, 170), (168, 230), (175, 300), (175, 330)].map { CGPoint(x: $0.0, y: $0.1) }, s: 36, a: 11, ph: 0),
        Langue(axe: [(206, 140), (222, 190), (220, 262)].map { CGPoint(x: $0.0, y: $0.1) }, s: 15, a: 7, ph: 1.9),
        Langue(axe: [(267, 200), (268, 240), (248, 300)].map { CGPoint(x: $0.0, y: $0.1) }, s: 17, a: 8, ph: 3.4),
        Langue(axe: [(317, 320), (300, 346), (272, 366)].map { CGPoint(x: $0.0, y: $0.1) }, s: 15, a: 6, ph: 4.6),
        Langue(axe: [(68, 307), (80, 336), (96, 362)].map { CGPoint(x: $0.0, y: $0.1) }, s: 14, a: 6, ph: 2.6)
    ]
    enum Couche { case contour, milieu, coeur }
    static let traces: [(Couche, String)] = [
        (.contour, "M182 471C150 472 118 458 98 440C80 424 66 404 61 382C57 362 60 330 68 307C72 322 80 334 88 336C90 316 94 298 104 286C116 274 132 264 138 254C146 240 150 226 146 212C142 198 130 186 126 168C122 150 124 132 128 116C132 96 144 74 158 56C162 76 158 104 162 126C166 148 184 166 200 178C206 184 208 200 208 236C212 200 213 170 206 140C226 156 234 176 235 198C236 220 228 236 222 250C218 260 216 268 218 276C222 282 226 284 230 282C242 280 254 262 260 244C264 230 262 214 267 200C274 214 277 236 275 256C273 274 262 290 250 302C240 314 236 332 242 350C246 358 252 362 260 366C276 366 296 352 306 340C312 334 315 328 317 320C321 336 320 362 313 380C306 402 296 420 280 436C258 456 222 471 182 471Z"),
        (.milieu, "M180 220C186 240 184 264 180 284C176 304 168 322 170 344C172 360 178 372 190 382C202 390 216 392 228 390C244 392 254 404 256 418C256 436 244 452 226 460C200 470 160 470 134 460C120 452 114 440 114 430C108 420 102 412 97 404C108 404 120 400 128 392C136 380 140 362 138 340C137 316 140 296 150 274C160 256 172 240 180 220Z"),
        (.milieu, "M215 262C212 232 210 196 210 158C220 176 228 196 228 214C228 236 222 250 215 262Z"),
        (.coeur, "M168 364C164 378 162 392 165 404C168 416 170 428 166 434C156 438 146 440 138 442C142 458 158 468 184 468C208 468 224 458 234 444C244 430 248 414 246 402C236 400 218 402 200 400C186 398 176 394 172 384C170 378 169 370 168 364Z")
    ]

    /// Un tracé : commandes (M, C, Z) et points, avec le poids de chaque point pour chaque langue
    struct Trace { var couche: Couche; var cmd: [Character]; var pts: [CGPoint]; var poids: [[(Int, CGFloat, CGVector, CGVector)]] }

    static let formes: [Trace] = traces.map { (couche: Couche, d: String) -> Trace in
        var cmd: [Character] = [], nums: [CGFloat] = [], cur = ""
        func flush() { if let v = Double(cur) { nums.append(CGFloat(v)) }; cur = "" }
        for ch in d {
            if ch.isLetter { flush(); cmd.append(ch) } else if ch == " " { flush() } else if ch == "-" { flush(); cur = "-" } else { cur.append(ch) }
        }
        flush()
        let pts = stride(from: 0, to: nums.count - 1, by: 2).map { CGPoint(x: nums[$0], y: nums[$0 + 1]) }
        return Trace(couche: couche, cmd: cmd, pts: pts, poids: pts.map(poids))
    }

    /// Poids d'un point pour chaque langue : proche de l'axe et haut dans la langue → bouge plus
    static func poids(_ p: CGPoint) -> [(Int, CGFloat, CGVector, CGVector)] {
        var out: [(Int, CGFloat, CGVector, CGVector)] = []
        for (g, l) in langues.enumerated() {
            let a = l.axe
            var lon: [CGFloat] = [], tot: CGFloat = 0
            for i in 0..<(a.count - 1) { let v = hypot(a[i + 1].x - a[i].x, a[i + 1].y - a[i].y); lon.append(v); tot += v }
            var best = CGFloat.greatestFiniteMagnitude, sb: CGFloat = 0, acc: CGFloat = 0
            for i in 0..<(a.count - 1) {
                let dx = a[i + 1].x - a[i].x, dy = a[i + 1].y - a[i].y, l2 = dx * dx + dy * dy
                let u = max(0, min(1, ((p.x - a[i].x) * dx + (p.y - a[i].y) * dy) / l2))
                let d = hypot(p.x - a[i].x - u * dx, p.y - a[i].y - u * dy)
                if d < best { best = d; sb = (acc + u * lon[i]) / tot }
                acc += lon[i]
            }
            let w = pow(1 - sb, 1.6) * exp(-pow(best / l.s, 2))
            guard w > 0.01, let t = a.first, let b = a.last else { continue }
            let len = hypot(t.x - b.x, t.y - b.y), ux = (t.x - b.x) / len, uy = (t.y - b.y) / len
            out.append((g, w, CGVector(dx: -uy, dy: ux), CGVector(dx: ux, dy: uy)))
        }
        return out
    }

    /// Tracé déformé à l'instant t (amp 0 = forme au repos)
    static func path(_ f: Trace, t: Double, amp: CGFloat, irregulier: Bool = false) -> Path {
        let o: [(CGFloat, CGFloat)] = langues.map { l in
            let x = sin(t * 2.2 + l.ph) + 0.35 * sin(t * 5.1 + l.ph * 1.7) + (irregulier ? 0.9 * sin(t * 1.3 + l.ph) * sin(t * 6.3) : 0)
            return (CGFloat(x), CGFloat(cos(t * 2.7 + l.ph) - 1))
        }
        func at(_ i: Int) -> CGPoint {
            var p = f.pts[i]
            guard amp != 0 else { return p }
            for (g, w, n, u) in f.poids[i] {
                let a = langues[g].a * amp * w, (s, c) = o[g]
                p.x += a * (s * n.dx + 0.35 * c * u.dx)
                p.y += a * (s * n.dy + 0.35 * c * u.dy)
            }
            return p
        }
        var path = Path(), k = 0
        for c in f.cmd {
            switch c {
            case "M": path.move(to: at(k)); k += 1
            case "C": path.addCurve(to: at(k + 2), control1: at(k), control2: at(k + 1)); k += 3
            default: path.closeSubpath()
            }
        }
        return path
    }

    static func gradient(_ c: [Color]) -> GraphicsContext.Shading {
        c.count == 1 ? .color(c[0]) : .linearGradient(Gradient(colors: c), startPoint: CGPoint(x: 0, y: 471), endPoint: CGPoint(x: 0, y: 60))
    }

    // MARK: Dessin

    /// Dessine la flamme dans un repère 340 × 565 (x de 20 à 360, y de -15 à 550), à l'instant t
    static func dessiner(_ ctx: inout GraphicsContext, palier p: FlammePalier, taille: Int, etat: FlammeEtat, t: Double, anime: Bool) {
        let k: CGFloat = [0.62, 0.8, 1][min(max(taille, 0), 2)], cx: CGFloat = 190, by: CGFloat = 471
        let pal = etat == .glace ? glace : p
        let amp: CGFloat = !anime || etat == .glace ? 0 : (etat == .faible ? 1.8 : 1)
        let auree = (p.halo || etat == .halo) && etat != .glace && etat != .braise && etat != .eteinte
        let tt = anime ? t : 0
        // Rayons de la légendaire
        if p.halo && etat != .glace && etat != .braise {
            let oy = by - 215 * k, ex = min(1, 168 / (245 * k))
            for i in 0..<16 {
                let a = Double(i) * .pi / 8, e = i % 2 == 1 ? 0.035 : 0.06, r1 = 175 * k, r2 = (i % 2 == 1 ? 0.86 : 1) * 245 * k
                func pt(_ r: CGFloat, _ b: Double) -> CGPoint { CGPoint(x: cx + r * CGFloat(cos(b)) * ex, y: oy + r * CGFloat(sin(b))) }
                var tri = Path(); tri.move(to: pt(r1, a - e)); tri.addLine(to: pt(r2, a)); tri.addLine(to: pt(r1, a + e)); tri.closeSubpath()
                var c = ctx
                c.opacity = 0.675 + 0.325 * cos(tt * 2 * .pi / 2.4 + (i % 2 == 1 ? .pi : 0))
                c.fill(tri, with: .color(i % 2 == 1 ? rayon2 : rayon1))
            }
        }
        var g = ctx
        g.translateBy(x: cx, y: by); g.scaleBy(x: k, y: k); g.translateBy(x: -188, y: -471)
        if etat == .glace {
            ctx.fill(Path(roundedRect: CGRect(x: cx - 150 * k, y: by - 428 * k, width: 282 * k, height: 442 * k), cornerRadius: 24 * k), with: .color(hx(0xCBEBFB)))
        }
        if etat == .braise {
            g.fill(Path(ellipseIn: CGRect(x: 98, y: 436, width: 180, height: 44)), with: .color(hx(0x3A2A22)))
            for (i, (x, y)) in [(-50.0, -8.0), (-15, -16), (20, -6), (52, -12), (0, 0)].enumerated() {
                let r = CGFloat(12 + 4 * (i % 2))
                var c = g
                c.opacity = anime ? 0.675 + 0.325 * cos(tt * 2 * .pi / 1.8 + Double(i) * 0.35 * 2 * .pi / 1.8) : 1
                c.fill(Path(ellipseIn: CGRect(x: 188 + x - r, y: 452 + y - r, width: 2 * r, height: 2 * r)), with: .color(hx(0xFF6A1A)))
            }
            return
        }
        let base = formes[0]
        if auree {
            let pulse = anime ? (1 - cos(tt * 2 * .pi / 2.2)) / 2 : 0
            let contour = path(base, t: tt, amp: amp)
            g.fill(contour, with: .color(or1)); g.stroke(contour, with: .color(or1), style: StrokeStyle(lineWidth: 40 + 18 * pulse, lineJoin: .round))
            g.fill(contour, with: .color(or2)); g.stroke(contour, with: .color(or2), style: StrokeStyle(lineWidth: 18 + 8 * pulse, lineJoin: .round))
        }
        for f in formes {
            let pth = path(f, t: tt, amp: amp, irregulier: etat == .faible)
            switch f.couche {
            case .contour: g.fill(pth, with: gradient(pal.o))
            case .milieu: g.fill(pth, with: gradient(pal.m))
            case .coeur: g.fill(pth, with: .color(pal.k))
            }
        }
        if p.braises && etat != .glace {
            for (i, (x, y)) in [(-110.0, 2.0), (-75, 12), (70, 10), (110, 0), (5, 20)].enumerated() {
                let r = 9 * k + 3
                var c = ctx
                c.opacity = anime ? 0.675 + 0.325 * cos(tt * 2 * .pi / 1.8 + Double(i) * 1.05) : 1
                c.fill(Path(ellipseIn: CGRect(x: cx + CGFloat(x) * k - r, y: by + CGFloat(y) * k - r, width: 2 * r, height: 2 * r)), with: .color(pal.m[0]))
            }
        }
        if p.vole && anime && etat != .glace {
            for (i, x) in [-55.0, -20, 30, 65].enumerated() {
                let u = (tt / 2.4 + Double(i) * 0.25).truncatingRemainder(dividingBy: 1)
                var c = ctx
                c.opacity = u < 0.15 ? u / 0.15 : 1 - u
                let px = cx + CGFloat(x) * k + CGFloat(u) * (i % 2 == 1 ? 20 : -20), py = by - 260 * k - CGFloat(u) * 230
                c.fill(Path(ellipseIn: CGRect(x: px - 7, y: py - 7, width: 14, height: 14)), with: .color(pal.m[pal.m.count - 1]))
            }
        }
        if p.etincelles && etat != .glace {
            for (i, (x, y)) in [(-140.0, -250.0), (130, -300), (-100, -380), (125, -170), (10, -450)].enumerated() {
                var c = ctx
                c.opacity = anime ? 0.675 + 0.325 * cos(tt * 2 * .pi / 1.8 + Double(i) * 1.4) : 1
                c.translateBy(x: cx + CGFloat(x) * k, y: by + CGFloat(y) * k); c.scaleBy(x: 3, y: 3)
                var s = Path()
                s.move(to: CGPoint(x: 0, y: -6)); s.addLine(to: CGPoint(x: 1.6, y: -1.6)); s.addLine(to: CGPoint(x: 6, y: 0)); s.addLine(to: CGPoint(x: 1.6, y: 1.6))
                s.addLine(to: CGPoint(x: 0, y: 6)); s.addLine(to: CGPoint(x: -1.6, y: 1.6)); s.addLine(to: CGPoint(x: -6, y: 0)); s.addLine(to: CGPoint(x: -1.6, y: -1.6)); s.closeSubpath()
                c.fill(s, with: .color(hx(0xFFF3B0)))
            }
        }
        if etat == .glace { blocDeGlace(&ctx, cx: cx, by: by, k: k) }
    }

    /// Flocons qui tombent devant le bloc de glace : gros à six branches et petits grains. La flamme et le bloc restent fixes.
    static func flocons(_ ctx: inout GraphicsContext, taille: Int, t: Double) {
        let k: CGFloat = [0.62, 0.8, 1][min(max(taille, 0), 2)], cx: CGFloat = 190, haut: CGFloat = 471 - 470 * k, chute = 520 * k
        // Avancement (0…1) et opacité d'un flocon : apparaît, tombe, s'efface
        func etape(_ decale: Double, _ duree: Double) -> (CGFloat, Double) {
            let f = (t + duree - decale).truncatingRemainder(dividingBy: duree) / duree
            return (CGFloat(f), 0.95 * (f < 0.12 ? f / 0.12 : f > 0.85 ? (1 - f) / 0.15 : 1))
        }
        // (x depuis le centre, taille, dérive, décalage, durée)
        let grains: [(Double, Double, Double, Double, Double)] = [(-105, 6.5, -13, 0, 3.8), (0, 5, 10, 1.2, 3.6), (110, 8, 16, 2.4, 4), (-55, 6.5, -8, 3.1, 3.7),
                                                                 (70, 5, -10, 0.6, 3.5), (-120, 8, 8, 2, 4.1), (30, 6.5, 13, 2.9, 3.9), (130, 5, -6, 1.5, 3.6)]
        for (x, r, dx, d, du) in grains {
            let (f, o) = etape(d, du), rr = CGFloat(r) * k
            let c = CGPoint(x: cx + CGFloat(x + dx * Double(f)) * k, y: haut + chute * f)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - rr / 2, y: c.y - rr / 2, width: rr, height: rr)), with: .color(hx(0xBFE6FF).opacity(o)))
        }
        var branche = Path()
        let traits: [(Double, Double, Double, Double)] = [(0, 0, 0, -10), (0, -6, -3, -9), (0, -6, 3, -9), (0, -2.5, -2, -4.5), (0, -2.5, 2, -4.5)]
        for (a, b, c, d) in traits {
            branche.move(to: CGPoint(x: a, y: b)); branche.addLine(to: CGPoint(x: c, y: d))
        }
        var flocon = Path()
        for i in 0..<6 { flocon.addPath(branche, transform: CGAffineTransform(rotationAngle: CGFloat(i) * .pi / 3)) }
        let gros: [(Double, Double, Double, Double, Double)] = [(-130, 29, -18, 0, 5.2), (40, 34, 13, 1.8, 5.8), (-40, 24, -10, 3.4, 5), (105, 26, 16, 0.9, 5.5), (-85, 31, 8, 4.3, 6)]
        for (i, (x, r, dx, d, du)) in gros.enumerated() {
            let (f, o) = etape(d, du)
            var c = ctx
            c.opacity = o
            c.translateBy(x: cx + CGFloat(x + dx * Double(f)) * k, y: haut + chute * f)
            c.rotate(by: .degrees((i % 2 == 0 ? 200 : -200) * Double(f)))
            c.scaleBy(x: CGFloat(r) * k / 24, y: CGFloat(r) * k / 24)
            c.stroke(flocon, with: .color(hx(0x4F9AD8).opacity(0.55)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            c.stroke(flocon, with: .color(.white), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        }
    }

    /// Bloc de glace en volume : dessus, côté, face avant laiteuse, reflets, fêlure, bulles et givre
    static func blocDeGlace(_ ctx: inout GraphicsContext, cx: CGFloat, by: CGFloat, k: CGFloat) {
        let x0 = cx - 150 * k, x1 = cx + 132 * k, y0 = by - 428 * k, y1 = by + 14 * k, dx = 34 * k, dy = -30 * k, r = 24 * k
        let blanc = Color.white
        var dessus = Path()
        dessus.move(to: CGPoint(x: x0 + r * 0.4, y: y0)); dessus.addLine(to: CGPoint(x: x0 + dx + r * 0.4, y: y0 + dy))
        dessus.addLine(to: CGPoint(x: x1 + dx, y: y0 + dy)); dessus.addLine(to: CGPoint(x: x1, y: y0)); dessus.closeSubpath()
        ctx.fill(dessus, with: .color(hx(0xEEF9FF)))
        ctx.stroke(dessus, with: .color(blanc), style: StrokeStyle(lineWidth: 3 * k + 1, lineJoin: .round))
        var cote = Path()
        cote.move(to: CGPoint(x: x1, y: y0)); cote.addLine(to: CGPoint(x: x1 + dx, y: y0 + dy))
        cote.addLine(to: CGPoint(x: x1 + dx, y: y1 + dy - r * 0.4)); cote.addLine(to: CGPoint(x: x1, y: y1 - r * 0.2)); cote.closeSubpath()
        ctx.fill(cote, with: .color(hx(0xA3D7F4)))
        ctx.stroke(cote, with: .color(hx(0xE8F7FF)), style: StrokeStyle(lineWidth: 3 * k + 1, lineJoin: .round))
        let face = Path(roundedRect: CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0), cornerRadius: r)
        ctx.fill(face, with: .linearGradient(Gradient(stops: [.init(color: blanc.opacity(0.55), location: 0), .init(color: hx(0xE6F6FF).opacity(0.18), location: 0.45),
                                                             .init(color: hx(0xB7E2F8).opacity(0.4), location: 1)]),
                                             startPoint: CGPoint(x: x0, y: y0), endPoint: CGPoint(x: x1, y: y1)))
        ctx.stroke(face, with: .color(hx(0xF4FBFF)), lineWidth: 4 * k + 1.5)
        var reflet = Path()
        reflet.move(to: CGPoint(x: x0 + 22 * k, y: y1 - 60 * k)); reflet.addLine(to: CGPoint(x: x0 + 22 * k, y: y0 + 40 * k))
        reflet.addQuadCurve(to: CGPoint(x: x0 + 42 * k, y: y0 + 22 * k), control: CGPoint(x: x0 + 22 * k, y: y0 + 22 * k))
        reflet.addLine(to: CGPoint(x: x0 + 150 * k, y: y0 + 22 * k))
        ctx.stroke(reflet, with: .color(blanc.opacity(0.85)), style: StrokeStyle(lineWidth: 9 * k, lineCap: .round))
        for (a, b, w, o) in [((x0 + 46 * k, y0 + 70 * k), (x0 + 46 * k, y0 + 150 * k), 5 * k, 0.6), ((x1 - 26 * k, y1 - 120 * k), (x1 - 26 * k, y1 - 40 * k), 6 * k, 0.5)] {
            var l = Path(); l.move(to: CGPoint(x: a.0, y: a.1)); l.addLine(to: CGPoint(x: b.0, y: b.1))
            ctx.stroke(l, with: .color(blanc.opacity(o)), style: StrokeStyle(lineWidth: w, lineCap: .round))
        }
        var fel = Path()
        var p = CGPoint(x: x1 - 14 * k, y: y0 + 120 * k)
        fel.move(to: p)
        for (ddx, ddy) in [(-40.0, 26.0), (10, 30), (-34, 22)] { p.x += CGFloat(ddx) * k; p.y += CGFloat(ddy) * k; fel.addLine(to: p) }
        fel.move(to: CGPoint(x: x1 - 54 * k, y: y0 + 146 * k)); fel.addLine(to: CGPoint(x: x1 - 78 * k, y: y0 + 132 * k))
        ctx.stroke(fel, with: .color(blanc.opacity(0.7)), style: StrokeStyle(lineWidth: 3 * k + 0.5, lineCap: .round, lineJoin: .round))
        for (x, y, rr) in [(-96.0, -300.0, 7.0), (-80, -262, 4), (88, -330, 5), (70, -96, 6), (-104, -130, 4)] {
            let rad = CGFloat(rr) * k + 1
            let c = Path(ellipseIn: CGRect(x: cx + CGFloat(x) * k - rad, y: by + CGFloat(y) * k - rad, width: 2 * rad, height: 2 * rad))
            ctx.fill(c, with: .color(blanc.opacity(0.25)))
            ctx.stroke(c, with: .color(blanc.opacity(0.8)), lineWidth: 1.6 * k + 0.4)
        }
        var givre = Path()
        givre.move(to: CGPoint(x: x0 + r, y: y1))
        let n = 9, w = (x1 - x0 - 2 * r) / CGFloat(n)
        for i in 0..<n {
            givre.addQuadCurve(to: CGPoint(x: x0 + r + CGFloat(i + 1) * w, y: y1),
                               control: CGPoint(x: x0 + r + (CGFloat(i) + 0.5) * w, y: y1 - (i % 2 == 1 ? 14 : 22) * k))
        }
        givre.closeSubpath()
        ctx.fill(givre, with: .color(blanc.opacity(0.8)))
    }
}

/// Vue de la flamme. Animée seulement si « Réduire les animations » est désactivé et `anime` est vrai.
struct FlammeView: View {
    var palier: Int
    var taille: Int
    var etat: FlammeEtat
    var anime = true
    /// Tests par image : flamme toujours immobile, quoi que fasse l'app derrière
    static var figee = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let p = Flamme.paliers[min(max(palier, 0), Flamme.paliers.count - 1)]
        // Glacée : la flamme reste fixe, seuls les flocons tombent
        let bouge = anime && !Self.figee && !reduceMotion && etat != .eteinte
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !bouge)) { tl in
            Canvas { ctx, size in
                let s = min(size.width / 340, size.height / 565)
                ctx.translateBy(x: (size.width - 340 * s) / 2, y: (size.height - 565 * s) / 2)
                ctx.scaleBy(x: s, y: s)
                ctx.translateBy(x: -20, y: 15)
                // Pas encore de flamme : la première flamme, en gris et immobile
                if etat == .eteinte { ctx.opacity = 0.35; ctx.addFilter(.grayscale(1)) }
                // En danger : la flamme de son palier, pâlie (maquette validée le 22/12)
                if etat == .faible { ctx.opacity = 0.92; ctx.addFilter(.saturation(0.3)) }
                Flamme.dessiner(&ctx, palier: p, taille: taille, etat: etat, t: tl.date.timeIntervalSinceReferenceDate, anime: bouge && etat != .glace)
                if bouge && etat == .glace { Flamme.flocons(&ctx, taille: taille, t: tl.date.timeIntervalSinceReferenceDate) }
            }
        }
        .aspectRatio(340 / 565, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
