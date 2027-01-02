import SwiftUI

/// « Aujourd'hui » en petit, le vrai écran avec ta séance, en plein écran ou en liste ; le toucher le choisit
struct VueEssai: View {
    let plein: Bool, choisie: Bool
    let hauteur: CGFloat
    let action: () -> Void
    /// Ses onglets et ses fenêtres à lui : rien ne s'ouvre dans la vraie page
    @State private var ui = UIState()

    /// Réglages à part : la vignette montre sa vue sans changer celle de l'appli
    private static func reglages(_ plein: Bool) -> UserDefaults {
        let u = UserDefaults(suiteName: plein ? "essai-plein" : "essai-liste")!
        u.set(plein, forKey: "accueilPleinEcran"); u.set(false, forKey: "memoVisible"); u.set(Store.today(), forKey: "reposVu")
        return u
    }
    private static let enPlein = reglages(true), enListe = reglages(false)

    var body: some View {
        VStack(spacing: 2) {
            GeometryReader { g in
                aujourdhui
                    .scaleEffect(g.size.width / 393, anchor: .topLeading)
                    .frame(width: g.size.width, height: g.size.height, alignment: .topLeading)
            }
            .frame(height: hauteur)
            .clipShape(RoundedRectangle(cornerRadius: 26))
            .overlay { cadre }
            .overlay(alignment: .topTrailing) { coche }
            .padding(.bottom, 12)
            Text(plein ? L("Plein écran") : L("Liste")).font(.body.weight(.bold)).foregroundStyle(T.ink)
            Text(plein ? L("Un exercice à la fois") : L("Toutes les étapes d'un coup")).font(.system(size: 14)).foregroundStyle(T.sub).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false).accessibilityHidden(true)
        .overlay {
            Button { Haptics.tap(); withAnimation(.snappy) { action() } } label: { Color.clear.contentShape(Rectangle()) }
                .accessibilityLabel(plein ? L("Plein écran") + ", " + L("Un exercice à la fois") : L("Liste") + ", " + L("Toutes les étapes d'un coup"))
                .accessibilityAddTraits(choisie ? .isSelected : []).accessibilityIdentifier(plein ? "essai-plein" : "essai-liste")
        }
    }

    /// Le vrai écran, à sa taille : sa zone sûre est faite à la main, 52 points pour l'heure
    private var aujourdhui: some View {
        TodayView(depliee: plein ? nil : 1).environment(ui).defaultAppStorage(plein ? Self.enPlein : Self.enListe)
            .frame(width: 393, height: 800).padding(.top, 52).background(T.bg)
            .overlay(alignment: .top) { etatIPhone }
    }

    @ViewBuilder private var cadre: some View {
        if choisie { RoundedRectangle(cornerRadius: 28).inset(by: -2).stroke(T.accent, lineWidth: 4) } else { RoundedRectangle(cornerRadius: 26).inset(by: -0.75).stroke(Color(hex: 0xD3D4CE), lineWidth: 1.5) }
    }

    @ViewBuilder private var coche: some View {
        if choisie { Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy)).foregroundStyle(.white).frame(width: 28, height: 28).background(Circle().fill(T.accent)).padding(10) }
    }

    private var etatIPhone: some View {
        HStack {
            Text(verbatim: "9:41").font(.system(size: 17, weight: .bold))
            Spacer()
            RoundedRectangle(cornerRadius: 4).frame(width: 27, height: 13)
        }
        .foregroundStyle(T.ink).padding(.leading, 52).padding(.trailing, 32).padding(.top, 18)
    }
}
