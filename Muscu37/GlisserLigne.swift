import SwiftUI

/// Le même ressort pour toutes les lignes qu'on glisse : il dépasse un peu, puis se pose
enum Ressort {
    static let ouvrir = Animation.spring(response: 0.42, dampingFraction: 0.62)
    static let fermer = Animation.spring(response: 0.38, dampingFraction: 0.78)
    /// Part de la largeur à partir de laquelle relâcher équivaut à toucher le bouton
    static let seuil: CGFloat = 0.6
    /// Au-delà de sa butée, la ligne résiste comme un élastique
    static func elastique(_ d: CGFloat) -> CGFloat { 22 * (1 - 1 / (d * 0.55 / 22 + 1)) }
}

/// Un bouton caché derrière la ligne
struct ActionGlissee {
    let nom: String, icone: String, couleur: Color, id: String
    let faire: () -> Void
}

/// Glisser une ligne vers la gauche : elle suit le doigt et découvre ses boutons ; tirée à fond, le dernier part tout seul.
/// Tempo (exercice en 3/7 déjà mesuré) et Retirer, ou Supprimer.
struct Glissable<Content: View>: View {
    @Binding var ouvert: Bool
    let tempo: (() -> Void)?
    let retirer: () -> Void
    let nom: String
    let marge: CGFloat
    let content: Content

    init(ouvert: Binding<Bool>, tempo: (() -> Void)?, nom: String = L("Retirer"), marge: CGFloat = 12, retirer: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        _ouvert = ouvert; self.tempo = tempo; self.retirer = retirer; self.nom = nom; self.marge = marge; self.content = content()
    }

    var body: some View {
        let actions = (tempo.map { [ActionGlissee(nom: L("Tempo"), icone: "arrow.counterclockwise", couleur: Color(hex: 0x8E8E93), id: "glisser-tempo", faire: $0)] } ?? [])
            + [ActionGlissee(nom: nom, icone: "trash.fill", couleur: T.accent, id: "glisser-retirer", faire: retirer)]
        content.padding(.horizontal, marge).background(T.card)
            .modifier(Glissement(ouvert: $ouvert, actions: actions))
            .padding(.horizontal, -marge)
            .accessibilityAction(named: Text(nom)) { retirer() }
    }
}

/// Le geste, à part : pendant le glissement, seul le décalage change, la ligne n'est pas redessinée (c'était la cause des à-coups)
private struct Glissement: ViewModifier {
    @Binding var ouvert: Bool
    let actions: [ActionGlissee]
    @State private var x: CGFloat = 0
    /// Départ du geste : place de la ligne et du doigt ; nil hors d'un glissement
    @State private var depart: (x: CGFloat, doigt: CGFloat)?
    /// Geste surtout vertical : il appartient au défilement
    @State private var vertical = false
    @State private var plein = false
    @State private var large: CGFloat = 361
    /// Le système a repris le geste (défilement, appel) : la ligne se remet en place
    @GestureState private var tenu = false
    private static let bouton: CGFloat = 74
    private var largeur: CGFloat { CGFloat(actions.count) * Self.bouton }

    func body(content: Content) -> some View {
        content
            // Un glissement commencé sur un bouton de la ligne ne le touche pas
            .disabled(ouvert || depart != nil)
            // Ligne ouverte : la toucher la referme
            .overlay { if ouvert { Color.clear.contentShape(Rectangle()).onTapGesture { ouvert = false }.accessibilityHidden(true) } }
            .offset(x: x)
            .background(alignment: .trailing) { boutons.opacity(x < 0 ? 1 : 0) }
            .clipped()
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { large = $0 }
            .simultaneousGesture(DragGesture(minimumDistance: 10, coordinateSpace: .global)
                .updating($tenu) { _, t, _ in t = true }
                .onChanged(suivre)
                .onEnded(lacher))
            .onChange(of: tenu) { _, t in if !t { DispatchQueue.main.async { vertical = false; if depart != nil { poser() } } } }
            .onChange(of: ouvert) { if depart == nil { poser() } }
    }

    private var boutons: some View {
        // Tirée plus loin que ses boutons, la ligne les étire ; à fond, il n'en reste qu'un
        let tire = max(0, -x - largeur)
        return ZStack(alignment: .trailing) {
            (plein ? actions[actions.count - 1] : actions[0]).couleur
            HStack(spacing: 0) {
                ForEach(actions, id: \.id) { a in
                    let dernier = a.id == actions.last?.id
                    if dernier || !plein {
                        Button { ouvert = false; a.faire() } label: {
                            VStack(spacing: 4) {
                                Image(systemName: a.icone).font(.title3.weight(.semibold))
                                Text(a.nom).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 5)
                            }
                            .foregroundStyle(.white).frame(width: Self.bouton).frame(maxHeight: .infinity).background(a.couleur)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier(a.id)
                        // À fond, le bouton rejoint le bord de la ligne
                        .offset(x: plein ? -tire - (largeur - Self.bouton) : -tire / 2)
                    }
                }
            }
        }
    }

    private func suivre(_ v: DragGesture.Value) {
        guard !vertical else { return }
        if depart == nil {
            guard abs(v.translation.width) > abs(v.translation.height) * 1.3 else { vertical = true; return }
            // La ligne part de sous le doigt : pas de saut des premiers points
            depart = (x, v.translation.width)
        }
        guard let depart else { return }
        let voulu = depart.x + v.translation.width - depart.doigt
        x = voulu > 0 ? Ressort.elastique(voulu) : max(voulu, -large)
        let p = -x > large * Ressort.seuil
        if p != plein {
            Haptics.tap()
            withAnimation(.snappy(duration: 0.22)) { plein = p }
        }
    }

    private func lacher(_ v: DragGesture.Value) {
        vertical = false
        guard depart != nil else { return }
        if plein {
            // Comme toucher le bouton : la ligne file au bout, puis revient derrière la question
            depart = nil
            withAnimation(Ressort.fermer) { x = -large }
            actions[actions.count - 1].faire()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { ouvert = false; poser() }
            return
        }
        // L'élan compte : un petit geste vif suffit
        let fin = x + v.predictedEndTranslation.width - v.translation.width
        depart = nil
        let o = fin < -largeur / 2
        if o != ouvert { ouvert = o } else { poser() }
    }

    private func poser() {
        depart = nil; vertical = false
        withAnimation(ouvert ? Ressort.ouvrir : Ressort.fermer) { x = ouvert ? -largeur : 0; plein = false }
    }
}
