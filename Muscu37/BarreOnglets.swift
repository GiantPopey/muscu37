import SwiftUI

/// Barre du bas (2.21) : pilule blanche opaque qui flotte, trois icônes au trait ; l'onglet ouvert en rouge sur gris.
/// Chaque page d'onglet pose la sienne : les pages ouvertes ensuite n'en ont pas.
struct BarreOnglets: View {
    static let hauteur: CGFloat = 62
    private static let onglets: [(nom: LocalizedStringKey, icone: String, id: String)] = [
        ("Aujourd'hui", "onglet-haltere", "onglet-aujourdhui"), ("Rangs", "onglet-coupe", "onglet-rangs"), ("Progrès", "onglet-courbe", "onglet-progres")]
    @Environment(UIState.self) private var ui
    let actif: Int

    /// Place prise au-dessus de la zone sûre : 22 points sous la barre ; 8 sur un iPhone à bouton (SE), plus court
    static func place(_ bas: CGFloat) -> CGFloat { bas > 0 ? hauteur + 22 - min(bas, 34) : hauteur + 8 }

    var body: some View {
        HStack(spacing: 0) { ForEach(0..<3, id: \.self) { bouton($0) } }
            .padding(4).frame(height: Self.hauteur)
            .background(Capsule().fill(T.card).shadow(color: .black.opacity(0.13), radius: 11, y: 6))
            .padding(.horizontal, 62)
            .accessibilityElement(children: .contain).accessibilityAddTraits(.isTabBar)
    }

    private func bouton(_ i: Int) -> some View {
        let o = Self.onglets[i], choisi = i == actif
        return Button { if choisi { ui.remonter += 1 } else { ui.tab = i } } label: {
            VStack(spacing: 1) {
                Image(decorative: o.icone).resizable().frame(width: 25, height: 25)
                Text(o.nom).font(.system(size: 11, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(choisi ? T.accent : T.ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Capsule().fill(choisi ? Color(hex: 0xECECE9) : .clear))
            .contentShape(Capsule())
        }
        .buttonStyle(Nu())
        .accessibilityAddTraits(choisi ? .isSelected : [])
        .accessibilityShowsLargeContentViewer { Image(decorative: o.icone); Text(o.nom) }
        .accessibilityIdentifier(o.id)
    }
}

/// Page d'un onglet : la barre en bas, un léger fondu derrière ; retoucher l'onglet ouvert revient en haut (élément « haut »)
struct PageOnglet: ViewModifier {
    let onglet: Int
    @Environment(UIState.self) private var ui

    func body(content: Content) -> some View {
        // La place est connue dès le premier dessin : mesurée après coup, elle ramenait le plein écran à la première étape sur un iPhone SE
        GeometryReader { g in
            ScrollViewReader { page in
                content
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        BarreOnglets(actif: onglet).frame(height: BarreOnglets.place(g.safeAreaInsets.bottom), alignment: .top).background { fondu }
                    }
                    .onChange(of: ui.remonter) { if ui.tab == onglet { withAnimation(.snappy) { page.scrollTo("haut", anchor: .top) } } }
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .toolbar(.hidden, for: .tabBar)
    }

    private var fondu: some View {
        LinearGradient(stops: [.init(color: T.bg.opacity(0), location: 0), .init(color: T.bg, location: 0.3)], startPoint: .top, endPoint: .bottom)
            .padding(.top, -14).ignoresSafeArea(edges: .bottom).allowsHitTesting(false)
    }
}
