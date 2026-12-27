import CoreText
import SwiftUI

/// Un nombre en tracé, centré sur (0, 0) : il se remplit, se fissure et se casse
enum Chiffres {
    static func trace(_ texte: String, taille: CGFloat) -> CGPath {
        let police = UIFont.systemFont(ofSize: taille, weight: .heavy)
        let ligne = CTLineCreateWithAttributedString(NSAttributedString(string: texte, attributes: [.font: police, .kern: -taille * 0.05]))
        let tout = CGMutablePath()
        for run in CTLineGetGlyphRuns(ligne) as? [CTRun] ?? [] {
            let n = CTRunGetGlyphCount(run)
            var glyphes = [CGGlyph](repeating: 0, count: n), places = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphes)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &places)
            for i in 0..<n {
                if let g = CTFontCreatePathForGlyph(police as CTFont, glyphes[i], nil) { tout.addPath(g, transform: CGAffineTransform(translationX: places[i].x, y: places[i].y)) }
            }
        }
        let b = tout.boundingBoxOfPath
        // Les lettres sont dessinées vers le haut : on les retourne
        var t = CGAffineTransform(scaleX: 1, y: -1).translatedBy(x: -b.midX, y: -b.midY)
        return tout.copy(using: &t) ?? tout
    }

    /// Taille pour tenir dans la largeur : 1, 2 ou 3 chiffres
    static func taille(_ texte: String, largeur: CGFloat) -> CGFloat { largeur * [0.86, 0.7, 0.5][min(max(texte.count, 1), 3) - 1] }
}

/// Hasard qui se répète : la même animation à chaque fois, donc testable image par image
struct Hasard {
    private var g: UInt64
    init(_ graine: UInt64) { g = graine }
    mutating func n() -> Double { g = (g &* 16_807) % 2_147_483_647; return Double(g) / 2_147_483_647 }
    mutating func n(_ a: Double, _ b: Double) -> Double { a + (b - a) * n() }
}

/// Courbes communes des animations
enum Courbe {
    static func seg(_ t: Double, _ a: Double, _ b: Double) -> Double { min(1, max(0, (t - a) / (b - a))) }
    static func sort(_ k: Double) -> Double { 1 - pow(1 - k, 3) }
    static func entre(_ k: Double) -> Double { k * k * k }
    /// Arrivée avec rebond
    static func ressort(_ t: Double, _ vitesse: Double, _ frein: Double) -> Double { t <= 0 ? 0 : 1 - exp(-frein * t) * cos(vitesse * t) }
}

extension GraphicsContext {
    func rond(_ c: CGPoint, _ r: CGFloat, _ s: Shading) { fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: s) }
}
