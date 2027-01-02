import SwiftUI

/// Palette retenue : clair et framboise.
enum T {
    static let accent = Color(hex: 0xD7193F)
    static let accentSoft = Color(hex: 0xFBE3E8)
    static let accentDark = Color(hex: 0xA3112F)
    static let bg = Color(hex: 0xF4F4F2)
    static let card = Color.white
    static let ink = Color(hex: 0x0B0B0C)
    static let sub = Color(hex: 0x5C5C60)
    static let line = Color(hex: 0xEDEDE9)
    static let ok = Color(hex: 0x1E8E4A)
    static let okSoft = Color(hex: 0xE2F3E8)
    static let part = Color(hex: 0x8A5A00)
    static let partSoft = Color(hex: 0xFFF4D6)
    static let skip = Color(hex: 0x5C5C60)

    /// Grands titres : même police que le reste (plus de version étroite ni de majuscules depuis la 2.16), réduite pour garder la même largeur
    static func display(_ size: CGFloat) -> Font { .system(size: (size * 0.8).rounded(), weight: .heavy) }
    static let feelLabels = [L("Trop facile"), L("Facile"), L("Normal"), L("Difficile"), L("Très difficile")]
    static let feelHints = [L("J'aurais pu en faire 4 de plus"), L("2 ou 3 de plus"), L("1 ou 2 de plus, bonne technique"),
                            L("Plus rien dans le réservoir"), L("Technique dégradée ou série ratée")]
    /// Cardio : l'effort se juge au souffle, pas aux répétitions
    static let cardioHints = [L("Je pouvais parler sans peine"), L("Je pouvais encore parler"), L("Souffle court, rythme tenu"),
                              L("Je parlais à peine"), L("À bout de souffle, rythme pas tenu")]
    static let feelColors = [Color(hex: 0x2F7DD1), Color(hex: 0x1E8E4A), Color(hex: 0x9AA0A6), Color(hex: 0xE08A00), Color(hex: 0xD7193F)]
}

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content.background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(T.card))
    }
}

extension View {
    func card() -> some View { modifier(CardBackground()) }
    /// Petit titre d'une partie : en minuscules depuis la 2.20
    func sectionLabel(_ color: Color = T.sub) -> some View {
        self.font(.subheadline.weight(.semibold)).textCase(nil).foregroundStyle(color)
    }
}

/// Bouton principal plein, en framboise.
struct PrimaryButton: ButtonStyle {
    var color: Color = T.accent
    var hauteur: CGFloat = 54
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: hauteur)
            .background(Capsule().fill(color.opacity(configuration.isPressed ? 0.8 : 1)))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

/// Bouton en capsule (séries automatiques, étalonnage)
struct PillButton: ButtonStyle {
    var fill: Color = T.card
    var ink: Color = T.ink
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.bold)).foregroundStyle(ink).lineLimit(1)
            .padding(.horizontal, 16).frame(height: 40)
            .frame(maxWidth: fill == T.card ? nil : .infinity)
            .background(Capsule().fill(fill.opacity(configuration.isPressed ? 0.8 : 1)))
    }
}

struct SecondaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(T.ink)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Capsule().fill(Color(hex: 0xE4E4E0).opacity(configuration.isPressed ? 0.7 : 1)))
    }
}

/// Barre d'haltérophilie dessinée aux couleurs d'un skin.
struct BarbellView: View {
    var skin: Skin
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            // Mesures de la planche 74, sur 140 × 60
            let u = min(w / 140, h / 60)
            func bloc(_ x: CGFloat, _ l: CGFloat, _ haut: CGFloat, _ coin: CGFloat, _ c: GraphicsContext.Shading) {
                ctx.fill(Path(roundedRect: CGRect(x: w / 2 + (x - 70) * u, y: (h - haut * u) / 2, width: l * u, height: haut * u), cornerRadius: coin * u), with: c)
            }
            bloc(4, 132, 6, 3, .color(Color(hex: 0x9AA3AD)))
            func disque(_ x: CGFloat, _ l: CGFloat, _ haut: CGFloat) {
                bloc(x, l, haut, 3, .linearGradient(Gradient(colors: [skin.plate.0, skin.plate.1]), startPoint: CGPoint(x: 0, y: (h - haut * u) / 2), endPoint: CGPoint(x: 0, y: (h + haut * u) / 2)))
            }
            for x in [22.0, 107] { disque(x, 11, 50) }
            for x in [35.0, 96] { disque(x, 9, 38) }
            for x in [46.0, 89] { bloc(x, 5, 14, 2, .color(T.ink)) }
        }
        .aspectRatio(140.0 / 60.0, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
