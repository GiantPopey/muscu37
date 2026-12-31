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
    static let skipSoft = Color(hex: 0xEDEDE9)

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
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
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

/// « Série finie » : contour rouge (le bouton plein reste celui du mode manuel)
struct OutlineButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.heavy)).foregroundStyle(T.accent)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Capsule().fill(T.card))
            .overlay(Capsule().strokeBorder(T.accent, lineWidth: 2))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// Petit bouton plein d'une carte (« Reprendre », « Restaurer ») : toujours sur une ligne
struct CapsuleRouge: ButtonStyle {
    /// Rose pâle : le rouge plein reste au bouton principal de la page
    var doux = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.heavy)).foregroundStyle(doux ? T.accent : .white).lineLimit(1).fixedSize()
            .padding(.horizontal, 13).frame(height: 40)
            .background(Capsule().fill((doux ? T.accentSoft : T.accent).opacity(configuration.isPressed ? 0.8 : 1)))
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
            let barH = h * 0.11
            ctx.fill(Path(roundedRect: CGRect(x: 0.04 * w, y: h / 2 - barH / 2, width: 0.92 * w, height: barH), cornerRadius: barH / 2),
                     with: .color(skin.bar))
            let grad = Gradient(colors: [skin.plate.0, skin.plate.1])
            for x in [0.14, 0.75] {
                let r = CGRect(x: x * w, y: h * 0.1, width: 0.11 * w, height: h * 0.8)
                ctx.fill(Path(roundedRect: r, cornerRadius: w * 0.035),
                         with: .linearGradient(grad, startPoint: CGPoint(x: r.minX, y: r.minY), endPoint: CGPoint(x: r.maxX, y: r.maxY)))
            }
            for x in [0.26, 0.665] {
                let r = CGRect(x: x * w, y: h * 0.21, width: 0.075 * w, height: h * 0.58)
                ctx.fill(Path(roundedRect: r, cornerRadius: w * 0.025), with: .color(skin.inner))
            }
        }
        .aspectRatio(104.0 / 56.0, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Verre « Liquid Glass » d'iOS 26 (comme la barre d'onglets) ; matériau flouté sur les versions plus anciennes
    @ViewBuilder func liquidGlass(_ radius: CGFloat) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.interactive(), in: .rect(cornerRadius: radius))
        } else {
            self.background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(.regularMaterial))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(T.line))
                .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        }
    }
}
