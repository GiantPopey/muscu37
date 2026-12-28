import SwiftUI

/// Essai guidé : une séance raccourcie, en 2 minutes, proposée une fois à l'ouverture puis dans Réglages › Aide.
/// Il a ses propres écrans et ne touche jamais au Store ni au coach : aucune séance, charge, XP, flamme, ni Santé.
@Observable
final class Essai {
    static let shared = Essai()
    enum Phase: Int { case proposition, accueil, serie, repos, derniere, ressenti, suivante, fin, bilan }

    /// Coupé pendant les tests, sauf ceux de l'essai
    @ObservationIgnored var actif = NSClassFromString("XCTestCase") == nil && (!Store.isUITest || ProcessInfo.processInfo.arguments.contains("-essai"))
    private(set) var phase: Phase?
    /// « Démarrer » est à l'écran : la bulle peut le montrer
    @ObservationIgnored var cibleVue = false
    @ObservationIgnored private let cle = "essaiPropose"

    /// Première ouverture de cette version, sans rien en cours : une seule fois, à tout le monde
    func proposer(si libre: Bool) {
        guard actif, libre, phase == nil, !UserDefaults.standard.bool(forKey: cle) || Store.isUITest else { return }
        phase = .proposition
        UserDefaults.standard.set(true, forKey: cle)
    }
    func lancer() { aller(.proposition) }
    func aller(_ p: Phase?) { cibleVue = false; withAnimation(.easeOut(duration: 0.25)) { phase = p } }
    func suite() { aller(phase.flatMap { Phase(rawValue: $0.rawValue + 1) }) }
}

/// Bouton « Démarrer » de l'accueil, éclairé par la bulle de l'essai
private struct CibleEssai: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

extension View {
    func cibleEssai(_ oui: Bool) -> some View { anchorPreference(key: CibleEssai.self, value: .bounds) { oui ? $0 : nil } }
    /// Écran où la bulle se pose, quand l'essai en est à « Aujourd'hui »
    func essaiAccueil() -> some View {
        overlayPreferenceValue(CibleEssai.self) { cible in
            if Essai.shared.phase == .accueil, let cible { AccueilEssai(cible: cible) }
        }
    }
}

/// Tout s'assombrit sauf « Démarrer » ; le toucher lance l'essai, jamais la vraie séance
private struct AccueilEssai: View {
    let cible: Anchor<CGRect>

    var body: some View {
        GeometryReader { g in
            let r = g[cible].insetBy(dx: -5, dy: -5), dessous = r.midY < g.size.height / 2
            ZStack(alignment: .topLeading) {
                Path { p in
                    p.addRect(CGRect(x: -50, y: -200, width: g.size.width + 100, height: g.size.height + 400))
                    p.addRoundedRect(in: r, cornerSize: CGSize(width: r.height / 2, height: r.height / 2))
                }
                .fill(T.ink.opacity(0.6), style: FillStyle(eoFill: true))
                .contentShape(Rectangle()).onTapGesture {}.accessibilityHidden(true)
                Button { Haptics.tap(); Essai.shared.suite() } label: { Color.clear.contentShape(Capsule()) }
                    .overlay(Capsule().strokeBorder(.white, lineWidth: 3))
                    .frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY)
                    .accessibilityLabel(Text("Démarrer")).accessibilityIdentifier("essai-demarrer")
                VStack {
                    if !dessous { Spacer(minLength: 0) }
                    BulleEssai(titre: L("Ta séance est prête"), texte: L("Touche « Démarrer » : le coach te guide du début à la fin."))
                    if dessous { Spacer(minLength: 0) }
                }
                .padding(.horizontal, 16)
                .padding(.top, dessous ? min(r.maxY + 16, g.size.height - 160) : 0)
                .padding(.bottom, dessous ? 0 : g.size.height - r.minY + 16)
                BandeauEssai().padding(.horizontal, 16)
            }
        }
        .onAppear { Essai.shared.cibleVue = true }
        .transition(.opacity)
        .accessibilityAddTraits(.isModal)
    }
}

/// « Essai · Rien n'est enregistré · Passer », en haut de chaque écran
struct BandeauEssai: View {
    var body: some View {
        HStack(spacing: 7) {
            Text("Essai").fontWeight(.heavy).foregroundStyle(T.accent)
            Text("Rien n'est enregistré").foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            Button("Passer") { Essai.shared.aller(nil) }.fontWeight(.bold).foregroundStyle(T.accent)
                .frame(minHeight: 44).contentShape(Rectangle()).accessibilityIdentifier("essai-passer")
        }
        .font(.footnote).padding(.horizontal, 14).frame(height: 36).background(Capsule().fill(Color(hex: 0xFBDDE4)))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

struct BulleEssai: View {
    let titre: String, texte: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titre).font(.headline.weight(.heavy)).foregroundStyle(T.ink)
            Text(texte).font(.subheadline).foregroundStyle(Color(hex: 0x3A3A3E)).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 18).padding(.vertical, 16)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(T.card).shadow(color: .black.opacity(0.22), radius: 12, y: 8))
        .accessibilityElement(children: .combine)
    }
}
