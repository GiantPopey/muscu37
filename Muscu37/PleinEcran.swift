import SwiftUI

/// Une étape par écran : on glisse vers le haut ou le bas pour voir les autres, à gauche ou à droite pour changer de jour. Rien ne démarre ni ne s'arrête en glissant.
struct PleinEcran: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    let a: Accueil
    @Binding var dayId: String
    @Binding var etape: Int?
    /// Ce que montre Aujourd'hui : plein écran ou liste
    @Binding var pleinEcran: Bool
    /// Le contenu d'un autre jour, pour le voir arriver pendant qu'on glisse
    let voisin: (String) -> Accueil
    let muscles: () -> Void
    let modifier: () -> Void
    /// Charges à revoir : une ligne sous le poids, qui ouvre la raison et le choix
    let conseils: [Advice]
    let revoir: (Advice) -> Void
    let rien: Bool
    let terminer: () -> Void
    let abandonner: () -> Void
    /// « Enregistrer » ou « Refaire » ; nil : lancer l'étape montrée
    let action: (Int?) -> Void
    @State private var engine = CoachEngine.shared
    @State private var serie: SerieTouchee?
    @State private var versCoach = false
    /// Glissement d'un jour à l'autre : décalage de la page, sens du geste (nil : pas encore connu)
    @State private var dx: CGFloat = 0
    @State private var lateral: Bool?
    /// Jour qu'on voit à côté pendant le glissement, et de quel côté (1 : à droite)
    @State private var cote: (jour: String, sens: CGFloat, etape: Int?)?
    @State private var tours = 0
    @Environment(\.accessibilityReduceMotion) private var reduit
    @State private var finGeste = Date.distantPast
    @GestureState private var doigt = false

    var body: some View {
        VStack(spacing: 0) {
            ChoixJour(a: a, dayId: $dayId).padding(.horizontal, 20).padding(.top, 2).padding(.bottom, 8)
            GeometryReader { g in
            // La page va jusqu'en bas de l'écran, sous la barre d'onglets : sinon chaque étape se décale un peu plus que la précédente
            let bas = g.safeAreaInsets.bottom, l = g.size.width
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(a.etapes) { e in
                        EtapePlein(a: a, e: e, visible: visible == e.id && !(engine.active && !engine.minimized), mini: engine.active && engine.minimized, petit: petit(g.size),
                                   conseils: conseils, revoir: revoir, toucher: { serie = SerieTouchee(id: $0) }, action: { if pose { action($0) } })
                            .padding(.bottom, bas)
                            .frame(width: g.size.width, height: g.size.height + bas)
                            .id(e.id)
                    }
                    // Après la dernière étape : ce qui reste, terminer ou abandonner
                    if a.commencee {
                        FinPlein(a: a, mini: engine.active && engine.minimized, rien: rien, aller: { i in withAnimation(.snappy) { etape = i } },
                                 terminer: { if a.aEnregistrer { action(nil) } else { terminer() } }, abandonner: abandonner)
                            .padding(.bottom, bas)
                            .frame(width: g.size.width, height: g.size.height + bas)
                            .id(a.etapes.count)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $etape)
            // Hauteur changée : la liste est refaite à l'étape montrée, sinon elle revenait à la première
            .id(g.size.height + bas)
            .scrollIndicators(.hidden)
            .scrollDisabled(dx != 0)
            // Un glissement commencé sur « + » ou un rond ne le touche pas
            .disabled(dx != 0)
            .ignoresSafeArea(edges: .bottom)
            .offset(x: dx)
            .background { if let c = cote { apercu(voisin(c.jour), c.etape, g.size, bas).offset(x: dx + c.sens * l) } }
            .simultaneousGesture(DragGesture(minimumDistance: 18, coordinateSpace: .global)
                .updating($doigt) { _, d, _ in d = true }
                .onChanged(suivre)
                .onEnded { lacher($0, l) })
            // Geste interrompu par le système : la page revient en place
            .onChange(of: doigt) { _, d in if !d, lateral != nil { lateral = nil; revenir() } }
            .overlay(alignment: .topTrailing) {
                ChoixVue(pleinEcran: $pleinEcran).padding(.trailing, 20)
            }
            // À côté du nom et de la charge du premier exercice. Pas sur le dernier écran : la liste des étapes prend toute la largeur
            .overlay(alignment: .topTrailing) {
                if visible < a.etapes.count {
                    colonne(petit(g.size)).padding(.trailing, petit(g.size) ? 20 : 16)
                        .padding(.top, EtapePlein.hautColonne(g.size.height, mini: engine.active && engine.minimized, sansBouton: a.etapes[visible].etat == .enCours))
                }
            }
            }
            .clipped()
        }
        .onAppear { if etape == nil { etape = a.prochaine ?? 0 } }
        .onChange(of: a.day.id) { etape = a.prochaine ?? 0 }
        .sheet(item: $serie, onDismiss: {
            guard versCoach else { return }
            versCoach = false
            engine.minimized = false
        }) { s in
            SeriesSheet(index: s.id, apres: { versCoach = true }).presentationDetents([.height(300)])
        }
    }

    /// iPhone SE : pas la place d'empiler dessins, noms et charges
    private func petit(_ t: CGSize) -> Bool { t.height < 500 }

    /// Un bouton touché en fin de glissement ne compte pas
    private var pose: Bool { dx == 0 && Date().timeIntervalSince(finGeste) > 0.3 }

    /// Jour voisin ; rien avant le premier ni après le dernier
    private func jour(suivant: Bool) -> String? {
        guard let i = P.days.firstIndex(where: { $0.id == a.day.id }) else { return nil }
        let j = i + (suivant ? 1 : -1)
        return P.days.indices.contains(j) ? P.days[j].id : nil
    }

    private func suivre(_ v: DragGesture.Value) {
        let t = v.translation
        if lateral == nil { lateral = abs(t.width) > abs(t.height) * 1.5 }
        // Au bout de la semaine : résistance
        guard lateral == true else { return }
        let j = jour(suivant: t.width < 0)
        if let j { cote = (j, t.width < 0 ? 1 : -1, nil) } else { cote = nil }
        tours += 1
        // Page encore en mouvement : elle rejoint le doigt sans sauter
        withAnimation(reduit ? nil : .interactiveSpring(response: 0.12)) { dx = j == nil ? t.width / 5 : t.width }
    }

    private func lacher(_ v: DragGesture.Value, _ largeur: CGFloat) {
        guard lateral == true else { lateral = nil; return }
        lateral = nil
        finGeste = Date()
        let t = v.translation.width, avant = t < 0
        guard abs(t) > 90 || abs(v.predictedEndTranslation.width) > 260, let j = jour(suivant: avant) else { return revenir() }
        Haptics.tap()
        // Le jour change tout de suite : un second glissement part de lui, même avant la fin du mouvement
        let ancien = a.day.id, vue = visible, depart = t + (avant ? largeur : -largeur)
        var sec = Transaction(); sec.disablesAnimations = true
        withTransaction(sec) {
            etape = voisin(j).prochaine ?? 0
            dayId = j
            cote = (ancien, avant ? -1 : 1, vue)
            dx = depart
        }
        revenir(vitesse: min(max(-v.velocity.width / depart, 0), 12))
    }

    /// La page finit sa course à la vitesse du doigt
    private func revenir(vitesse: CGFloat = 0) {
        tours += 1
        let tour = tours
        withAnimation(reduit ? nil : .interpolatingSpring(duration: 0.3, bounce: 0, initialVelocity: vitesse)) { dx = 0 } completion: {
            if tour == tours { cote = nil }
        }
    }

    /// L'étape que montrera le jour voisin, immobile ; celle qu'on regardait, sur la page qui sort
    @ViewBuilder private func apercu(_ v: Accueil, _ etape: Int?, _ taille: CGSize, _ bas: CGFloat) -> some View {
        if let e = v.etapes.first(where: { $0.id == etape }) ?? v.etapes.first(where: { $0.id == v.prochaine ?? 0 }) {
            EtapePlein(a: v, e: e, visible: false, mini: engine.active && engine.minimized, petit: petit(taille), conseils: [], revoir: { _ in }, toucher: { _ in }, action: { _ in })
                .frame(width: taille.width, height: taille.height)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
    }

    private var visible: Int { min(etape ?? a.prochaine ?? 0, max(0, a.etapes.count - (a.commencee ? 0 : 1))) }

    /// Muscles de la séance, modifier : les mêmes pages que depuis la liste ; sans leur nom sur un petit iPhone
    private func colonne(_ petit: Bool) -> some View {
        VStack(spacing: petit ? 8 : 14) {
            rond(L("Muscles"), id: "muscles-du-jour", petit, muscles) { Image("plein-muscles").resizable().frame(width: 22, height: 22) }
            rond(L("Modifier"), id: a.saved != nil ? "seance-du-jour" : "Modifier", petit, modifier) { Image("plein-crayon").resizable().frame(width: 22, height: 22) }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func rond(_ nom: String, id: String, _ petit: Bool, _ action: @escaping () -> Void, @ViewBuilder icone: () -> some View) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                icone().foregroundStyle(T.ink).frame(width: petit ? 44 : 48, height: petit ? 44 : 48).background(Circle().fill(T.card))
                if !petit { Text(nom).font(.caption.weight(.semibold)).foregroundStyle(T.ink).lineLimit(1).fixedSize().frame(width: 60) }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nom)
        .accessibilityIdentifier(id)
    }
}

struct SerieTouchee: Identifiable { let id: Int }
