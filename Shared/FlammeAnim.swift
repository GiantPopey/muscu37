import SwiftUI

/// La flamme de l'app en mouvement : 38 dessins, 12 par seconde, en boucle (animation validée le 25/12).
/// Contours rangés dans `flamme.bin` (repère de `Flamme`), dessinés aux couleurs du palier. Fichier absent (widget) : flamme immobile.
enum FlammeAnim {
    struct Dessin {
        /// Couches du bas vers le haut ; étincelles détachées à part, avec leur point le plus haut
        var fixes: [(Flamme.Couche, Path)]
        var etincelles: [(haut: CGFloat, path: Path)]
        /// Le corps seul : l'auréole ne suit pas les étincelles
        var corps: Path
    }
    static let parSeconde = 12.0

    static let dessins: [Dessin] = {
        guard let u = Bundle.main.url(forResource: "flamme", withExtension: "bin"), let d = try? Data(contentsOf: u) else { return [] }
        return lire([UInt8](d))
    }()

    /// Nombres de 16 bits : dessins, puis pour chaque couche ses contours (le plus grand d'abord) et leurs points
    static func lire(_ o: [UInt8]) -> [Dessin] {
        var i = 0
        func n() -> Int { defer { i += 2 }; return i + 1 < o.count ? Int(o[i]) | Int(o[i + 1]) << 8 : 0 }
        func contour() -> Path {
            var p = Path()
            for k in 0..<n() {
                let q = CGPoint(x: CGFloat(n()) / 32 - 200, y: CGFloat(n()) / 32 - 200)
                if k == 0 { p.move(to: q) } else { p.addLine(to: q) }
            }
            p.closeSubpath()
            return p
        }
        return (0..<n()).map { _ in
            var d = Dessin(fixes: [], etincelles: [], corps: Path())
            for couche in [Flamme.Couche.contour, .milieu, .coeur] {
                let tous = (0..<n()).map { _ in contour() }
                var p = Path()
                for (k, c) in tous.enumerated() {
                    // Au-dessus du corps : une étincelle
                    if couche == .contour, k > 0, c.boundingRect.maxY < tous[0].boundingRect.minY + 60 { d.etincelles.append((c.boundingRect.minY, c)) } else { p.addPath(c) }
                }
                if couche == .contour, let c = tous.first { d.corps = c }
                d.fixes.append((couche, p))
            }
            return d
        }
    }

    /// Dessin de l'instant `t` ; une étincelle plus haute que `plafond` serait coupée par le bord : elle n'est pas dessinée
    static func dessin(t: Double, plafond: CGFloat) -> (corps: Path, couches: [(Flamme.Couche, Path)])? {
        guard !dessins.isEmpty else { return nil }
        let d = dessins[Int((t * parSeconde).rounded(.down)) % dessins.count]
        var c = d.fixes
        for e in d.etincelles where e.haut > plafond { c[0].1.addPath(e.path) }
        return (d.corps, c)
    }
}
