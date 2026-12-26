import SwiftUI

/// Guide des premières ouvertures : une bulle par écran, à son premier affichage. « Passer » l'arrête jusqu'à la prochaine ouverture,
/// « Ne plus afficher » pour de bon ; Réglages › Aide le fait revenir.
@Observable
final class Guide {
    static let shared = Guide()
    enum Bulle: Int, CaseIterable { case demarrer, serie, ressenti, flamme }

    /// Coupé pendant les tests, sauf ceux du guide
    var actif = NSClassFromString("XCTestCase") == nil && (!Store.isUITest || ProcessInfo.processInfo.arguments.contains("-guide"))
    private(set) var vues: Set<Bulle> = []
    private(set) var passe = false
    private(set) var termine = UserDefaults.standard.bool(forKey: "guideTermine")

    func montre(_ b: Bulle) -> Bool { actif && !termine && !passe && !vues.contains(b) }

    func suivant(_ b: Bulle, plusAfficher: Bool) {
        vues.insert(b)
        if plusAfficher { finir(true) }
    }
    func passer(plusAfficher: Bool) {
        passe = true
        if plusAfficher { finir(true) }
    }
    func revoir() {
        vues = []
        passe = false
        finir(false)
    }
    private func finir(_ oui: Bool) {
        termine = oui
        UserDefaults.standard.set(oui, forKey: "guideTermine")
    }
}

extension Guide.Bulle {
    var titre: String {
        switch self {
        case .demarrer: L("Touche « Démarrer »")
        case .serie: L("Fais ta série, puis « Fait »")
        case .ressenti: L("Dis comment c'était")
        case .flamme: L("Garde ta flamme allumée")
        }
    }
    var texte: String {
        switch self {
        case .demarrer: L("La séance du jour est déjà choisie. Le coach te guide du début à la fin.")
        case .serie: L("Le repos se lance tout seul. Touche le poids si la charge est trop facile ou trop lourde.")
        case .ressenti: L("L'app s'en sert pour te conseiller la bonne charge la prochaine fois.")
        case .flamme: L("2 séances en 7 jours suffisent. Elle grandit chaque semaine.")
        }
    }
}

/// Zone éclairée par la bulle
private struct CibleGuide: PreferenceKey {
    static var defaultValue: [Guide.Bulle: Anchor<CGRect>] { [:] }
    static func reduce(value: inout [Guide.Bulle: Anchor<CGRect>], nextValue: () -> [Guide.Bulle: Anchor<CGRect>]) { value.merge(nextValue()) { a, _ in a } }
}

extension View {
    /// Ce que la bulle montre (nil : rien, par exemple une page cachée)
    func guideCible(_ b: Guide.Bulle?) -> some View {
        anchorPreference(key: CibleGuide.self, value: .bounds) { a in b.map { [$0: a] } ?? [:] }
    }
    /// Écran où la bulle se pose ; elle attend que sa cible soit affichée
    func guide(_ b: Guide.Bulle, si pret: Bool = true) -> some View {
        overlayPreferenceValue(CibleGuide.self) { cibles in
            if pret, Guide.shared.montre(b), let c = cibles[b] { BulleGuide(bulle: b, cible: c) }
        }
    }
}

private struct BulleGuide: View {
    let bulle: Guide.Bulle
    let cible: Anchor<CGRect>
    @State private var plusAfficher: Bool

    init(bulle: Guide.Bulle, cible: Anchor<CGRect>) {
        self.bulle = bulle; self.cible = cible
        // La dernière bulle lue, le guide a tout dit
        _plusAfficher = State(initialValue: bulle == .flamme)
    }

    var body: some View {
        GeometryReader { g in
            let r = g[cible].insetBy(dx: -5, dy: -5), dessous = r.midY < g.size.height / 2
            ZStack(alignment: dessous ? .top : .bottom) {
                // Tout s'assombrit, sauf la zone montrée
                Path { p in
                    p.addRect(CGRect(x: -50, y: -200, width: g.size.width + 100, height: g.size.height + 400))
                    p.addRoundedRect(in: r, cornerSize: CGSize(width: min(28, r.height / 2), height: min(28, r.height / 2)))
                }
                .fill(Color(hex: 0x0B0B0C).opacity(0.6), style: FillStyle(eoFill: true))
                .contentShape(Rectangle())
                .onTapGesture {}
                .accessibilityHidden(true)
                carte.padding(.horizontal, 16)
                    .padding(dessous ? .top : .bottom, // Petit iPhone : la bulle reste entière, quitte à couvrir un peu la zone montrée
                    max(12, min(dessous ? r.maxY + 16 : g.size.height - r.minY + 16, g.size.height - 250)))
            }
        }
        .transition(.opacity)
        .accessibilityAddTraits(.isModal)
    }

    private var carte: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 5) {
                    ForEach(Guide.Bulle.allCases, id: \.self) { b in
                        Capsule().fill(b == bulle ? T.accent : Color(hex: 0xD6D6D1)).frame(width: b == bulle ? 18 : 7, height: 7)
                    }
                }
                .accessibilityHidden(true)
                Spacer()
                Button("Passer") { withAnimation { Guide.shared.passer(plusAfficher: plusAfficher) } }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(T.sub).frame(minHeight: 36)
                    .accessibilityIdentifier("guide-passer")
            }
            Text(bulle.titre).font(.headline.weight(.heavy)).foregroundStyle(T.ink)
            Text(bulle.texte).font(.subheadline).foregroundStyle(Color(hex: 0x3A3A3E)).fixedSize(horizontal: false, vertical: true)
            HStack {
                Button { plusAfficher.toggle() } label: {
                    Label { Text("Ne plus afficher") } icon: {
                        Image(systemName: plusAfficher ? "checkmark.square.fill" : "square").font(.title3).foregroundStyle(plusAfficher ? T.accent : Color(hex: 0xBDBDB8))
                    }
                    .font(.subheadline).foregroundStyle(T.ink).frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(plusAfficher ? .isSelected : [])
                .accessibilityIdentifier("guide-plus")
                Spacer()
                Button(bulle == .flamme ? L("C'est parti") : L("J'ai compris")) { withAnimation { Guide.shared.suivant(bulle, plusAfficher: plusAfficher) } }
                    .buttonStyle(CapsuleRouge())
                    .accessibilityIdentifier("guide-suivant")
            }
            .padding(.top, 2)
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(T.card).shadow(color: .black.opacity(0.25), radius: 24, y: 10))
    }
}
