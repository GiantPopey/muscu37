import SwiftUI

/// Essai guidé : une séance raccourcie, en 3 minutes, proposée une fois à l'ouverture puis dans Profil › Aide, en entier ou par partie.
/// Il a ses propres écrans et ne touche jamais au Store ni au coach : aucune séance, charge, XP, flamme, tempo, ni Santé.
/// Seuls la vue, la voix et le ton choisis sont gardés.
@Observable
final class Essai {
    static let shared = Essai()
    enum Phase: Equatable { case proposition, nouveaute, vue, serie, repos, derniere, voix, trois, tempo, quatre, ressenti, suivante, fin, bilan }
    enum Partie: String, CaseIterable, Identifiable {
        case vue, force, voix, cycle, fin
        var id: String { rawValue }
        var pages: [Phase] {
            switch self {
            case .vue: [.vue]
            case .force: [.serie, .repos, .derniere]
            case .voix: [.voix]
            case .cycle: [.trois, .tempo, .quatre]
            case .fin: [.ressenti, .suivante, .fin]
            }
        }
        var nom: String {
            switch self {
            case .vue: L("Plein écran ou liste")
            case .force: L("Force")
            case .voix: L("Voix du coach")
            case .cycle: L("3/7 et tempo")
            case .fin: L("Ressenti, étape suivante et fin")
            }
        }
        var duree: String {
            switch self {
            case .vue, .voix: L("20 secondes")
            case .force, .cycle: L("40 secondes")
            case .fin: L("1 minute")
            }
        }
    }

    /// Coupé pendant les tests, sauf ceux de l'essai
    @ObservationIgnored var actif = NSClassFromString("XCTestCase") == nil && (!Store.isUITest || ProcessInfo.processInfo.arguments.contains("-essai"))
    private(set) var phase: Phase?
    /// Pages qui suivent celle-ci
    @ObservationIgnored private var reste: [Phase] = []

    /// À l'ouverture, sans rien en cours, une seule fois : tout l'essai à une nouvelle installation, la voix du coach à qui a déjà vu l'essai
    func proposer(si libre: Bool) {
        let u = UserDefaults.standard, vu = u.bool(forKey: "essaiPropose")
        guard actif, libre, phase == nil, !vu || !u.bool(forKey: "voixProposee") else { return }
        u.set(true, forKey: "essaiPropose")
        u.set(true, forKey: "voixProposee")
        if vu { aller(.nouveaute) } else { lancer() }
    }

    func lancer() {
        reste = Partie.allCases.flatMap(\.pages) + [.bilan]
        aller(.proposition)
    }
    /// Une seule partie, ou la voix puis le 3/7 depuis « La voix du coach est arrivée »
    func jouer(_ parties: Partie...) {
        reste = parties.flatMap(\.pages) + [.bilan]
        aller(reste.removeFirst())
    }
    /// Page suivante. `de` : celle qu'on quitte ; un second toucher pendant le fondu ne saute pas une page
    func suite(_ de: Phase) {
        guard de == phase else { return }
        aller(reste.isEmpty ? nil : reste.removeFirst())
    }
    func fermer() { aller(nil) }
    private func aller(_ p: Phase?) { withAnimation(.easeOut(duration: 0.25)) { phase = p } }
}

/// « Essai · rien n'est enregistré » et « Passer », en haut de chaque écran
struct BandeauEssai: View {
    /// Étape suivante : le texte est dessiné dans le liquide, il n'y a ici que le bouton
    var texte = true
    var body: some View {
        HStack(spacing: 8) {
            TexteEssai().opacity(texte ? 1 : 0).accessibilityHidden(!texte)
            Spacer(minLength: 4)
            Button("Passer") { Essai.shared.fermer() }.font(.subheadline.weight(.bold)).foregroundStyle(T.ink).buttonStyle(Nu())
                .padding(.horizontal, 17).frame(height: 44).background(Capsule().fill(T.card)).fixedSize().accessibilityIdentifier("essai-passer")
        }
        .padding(.leading, 22).padding(.trailing, 18)
        // À 58 points du haut, comme les boutons du coach
        .padding(.vertical, -1)
    }
}

struct TexteEssai: View {
    var encre = T.ink
    var body: some View {
        (Text("Essai").bold().foregroundColor(encre) + Text(verbatim: " · ") + Text("rien n'est enregistré"))
            .font(.subheadline).foregroundStyle(encre == .white ? .white : T.sub).lineLimit(1).minimumScaleFactor(0.7)
    }
}

/// L'explication de la page, en bas
struct BulleEssai: View {
    let titre: String, texte: String
    /// Fin de l'essai (planche 70) : plus large, textes un peu plus petits
    var large = false
    var mini: CGFloat = 0
    var body: some View {
        VStack(alignment: .leading, spacing: large ? 3 : 4) {
            Text(titre).font(.system(size: large ? 17 : 18, weight: large ? .bold : .heavy)).foregroundStyle(T.ink)
            Text(texte).font(.system(size: large ? 15 : 15.5)).foregroundStyle(large ? T.sub : Color(hex: 0x3F3F44)).lineSpacing(3)
        }
        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, large ? 18 : 20).padding(.vertical, 17)
        .frame(maxWidth: .infinity, minHeight: mini, alignment: .topLeading).card()
        .padding(.horizontal, large ? 16 : 20)
        .accessibilityElement(children: .combine)
    }
}

/// Une page de l'essai : ce qu'elle montre, puis ses boutons en bas. Sur un petit iPhone elle se resserre, puis défile.
struct PageEssai<Contenu: View, Bas: View>: View {
    /// Place du contenu sur un iPhone de 852 points ; `manque` : ce qui manque sur celui-ci
    var place: CGFloat = 649
    var sous: CGFloat = 14
    @ViewBuilder let contenu: (_ manque: CGFloat) -> Contenu
    @ViewBuilder let bas: () -> Bas
    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { g in
                ScrollView {
                    VStack(spacing: 0) { contenu(max(0, place - g.size.height)) }
                        .multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: g.size.height, alignment: .top)
                }
                .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
            }
            VStack(spacing: 10, content: bas).padding(.horizontal, 20).padding(.bottom, sous)
        }
    }
}
