import XCTest
@testable import Muscu37

/// Le ressort des lignes qu'on glisse
@MainActor
final class GlissementTests: XCTestCase {
    func testRessort() {
        let r = RessortLigne()
        r.suivre(-40)
        XCTAssertEqual(r.vue, -40, "Au doigt, la ligne ne traîne pas")
        // Lâchée avec de l'élan : elle dépasse un peu, puis se pose pile sur les boutons
        r.aller(-64, vitesse: -900, reponse: 0.4, frein: 0.72)
        var loin: CGFloat = 0
        for _ in 0..<180 { r.avancer(1 / 60); loin = min(loin, r.x) }
        XCTAssertLessThan(loin, -66)
        XCTAssertEqual(r.x, -64)
        // Le petit saut du cran ne fait rien bouger d'un coup au lâcher
        r.suivre(-200); r.passer(true)
        for _ in 0..<120 { r.avancer(1 / 60) }
        let avant = r.vue
        XCTAssertEqual(avant, -212, accuracy: 0.1)
        r.aller(0, reponse: 0.38, frein: 0.82)
        XCTAssertEqual(r.vue, avant, accuracy: 0.001)
        for _ in 0..<180 { r.avancer(1 / 60) }
        XCTAssertEqual(r.vue, 0)
        XCTAssertLessThan(RessortLigne.elastique(10_000, max: 26), 26, "La résistance a une limite")
    }
}
