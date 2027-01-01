import SwiftUI

/// Position d'une ligne qu'on glisse. Le ressort est calculé ici : lâchée, la ligne garde l'élan du doigt et se rattrape en plein vol
@Observable @MainActor
final class RessortLigne: NSObject {
    /// Décalage de la ligne, et passage du cran (0 : le bouton suit ; 1 : relâcher agit)
    private(set) var x: CGFloat = 0
    private(set) var cran: CGFloat = 0
    @ObservationIgnored private var vx: CGFloat = 0
    @ObservationIgnored private var vc: CGFloat = 0
    /// nil : la ligne est au doigt
    @ObservationIgnored private var butX: CGFloat?
    @ObservationIgnored private var butC: CGFloat = 0
    @ObservationIgnored private var reponse: CGFloat = 0.38
    @ObservationIgnored private var frein: CGFloat = 0.82
    @ObservationIgnored private var lien: CADisplayLink?
    @ObservationIgnored private var dernier: CFTimeInterval = 0

    func suivre(_ v: CGFloat) { butX = nil; vx = 0; x = v }
    func passer(_ p: Bool) { butC = p ? 1 : 0; lancer() }

    func aller(_ but: CGFloat, vitesse: CGFloat = 0, reponse: CGFloat, frein: CGFloat) {
        // Le petit saut du cran rejoint la position : rien ne bouge d'un coup au lâcher
        x = vue; cran = 0; vc = 0; butC = 0
        butX = but; vx = vitesse; self.reponse = reponse
        self.frein = UIAccessibility.isReduceMotionEnabled ? 1 : frein
        lancer()
    }

    /// Ce qu'on voit : passé le cran, la ligne saute un peu, comme dans Mail
    var vue: CGFloat { x + (x < 0 ? -12 * cran : 0) }

    private func lancer() {
        guard lien == nil else { return }
        dernier = CACurrentMediaTime()
        let l = CADisplayLink(target: self, selector: #selector(image))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        lien = l
    }

    @objc private func image() {
        let t = CACurrentMediaTime(), dt = min(0.034, max(0, t - dernier))
        dernier = t
        avancer(dt)
        if butX == nil || (x == butX && vx == 0), cran == butC, vc == 0 { lien?.invalidate(); lien = nil }
    }

    func avancer(_ dt: CGFloat) {
        let h = dt / 6
        for _ in 0..<6 {
            if let b = butX { let w = 2 * .pi / reponse; vx += (-w * w * (x - b) - 2 * frein * w * vx) * h; x += vx * h }
            let w = 2 * CGFloat.pi / 0.26; vc += (-w * w * (cran - butC) - 1.4 * w * vc) * h; cran += vc * h
        }
        if let b = butX, abs(x - b) < 0.3, abs(vx) < 5 { x = b; vx = 0 }
        if abs(cran - butC) < 0.004, abs(vc) < 0.05 { cran = butC; vc = 0 }
    }

    /// Au-delà d'une butée, la ligne résiste comme un élastique
    static func elastique(_ d: CGFloat, max m: CGFloat) -> CGFloat { m * (1 - 1 / (d * 0.55 / m + 1)) }
    /// Part de la largeur à partir de laquelle relâcher équivaut à toucher le bouton (mesurée dans Mail)
    static let seuil: CGFloat = 0.52
}

/// Un bouton caché derrière la ligne
struct ActionGlissee {
    let nom: String, icone: String, couleur: Color, id: String
    let faire: () -> Void
}

/// Glisser une ligne vers la gauche, comme dans Mail : elle se détache et découvre ses boutons ronds ; tirée à fond, le dernier part tout seul.
/// Tempo (exercice en 3/7 déjà mesuré) ou Ajouter (étape), et Retirer, ou Supprimer. La ligne reste ouverte sous la question : `ouvert` repasse à faux quand elle se ferme.
struct Glissable<Content: View>: View {
    @Binding var ouvert: Bool
    let tempo: (() -> Void)?
    /// Une étape : en ajouter une après elle
    let ajouter: (() -> Void)?
    let retirer: () -> Void
    let nom: String
    let marge: CGFloat
    /// Ligne d'une liste : elle se teinte et s'arrondit en se détachant. Une carte seule l'est déjà
    let teinte: Bool
    let content: Content

    init(ouvert: Binding<Bool>, tempo: (() -> Void)?, nom: String = L("Retirer"), marge: CGFloat = 12, teinte: Bool = true, ajouter: (() -> Void)? = nil, retirer: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        _ouvert = ouvert; self.tempo = tempo; self.ajouter = ajouter; self.retirer = retirer; self.nom = nom; self.marge = marge; self.teinte = teinte; self.content = content()
    }

    var body: some View {
        let actions = (tempo.map { t in [ActionGlissee(nom: L("Tempo"), icone: "arrow.counterclockwise", couleur: Color(hex: 0x8E8E93), id: "glisser-tempo") { ouvert = false; t() }] } ?? [])
            + (ajouter.map { [ActionGlissee(nom: L("Ajouter"), icone: "plus", couleur: T.ink, id: "glisser-ajouter", faire: $0)] } ?? [])
            + [ActionGlissee(nom: nom, icone: "trash.fill", couleur: T.accent, id: "glisser-retirer", faire: retirer)]
        content.padding(.horizontal, marge)
            .modifier(Glissement(ouvert: $ouvert, actions: actions, teinte: teinte))
            .padding(.horizontal, -marge)
            .accessibilityAction(named: Text(nom)) { retirer() }
            .accessibilityActions { if let ajouter { Button("Ajouter", action: ajouter) } }
    }
}

/// Le geste, à part : pendant le glissement, seul le décalage change, la ligne n'est pas redessinée
struct Glissement: ViewModifier {
    @Binding var ouvert: Bool
    let actions: [ActionGlissee]
    var teinte = false
    /// Barre posée sur la page : le nom du bouton a son propre fond
    var flottant = false
    @State private var r = RessortLigne()
    /// Départ du geste : place de la ligne et du doigt ; nil hors d'un glissement
    @State private var depart: (x: CGFloat, doigt: CGFloat)?
    @State private var plein = false
    @State private var lachee = false
    @State private var taille = CGSize(width: 361, height: 64)
    private static let ecart: CGFloat = 10
    /// Ligne basse : boutons un peu plus petits, sans leur nom dessous
    private var nomme: Bool { taille.height >= 60 }
    private var rond: CGFloat { nomme ? 44 : min(44, max(30, taille.height - 6)) }
    private var largeur: CGFloat { CGFloat(actions.count) * (rond + Self.ecart) + Self.ecart }

    func body(content: Content) -> some View {
        content
            // Toute la ligne se tire, même ses espaces vides et son dessin
            .contentShape(Rectangle())
            // Un glissement commencé sur un bouton de la ligne ne le touche pas
            .disabled(ouvert || depart != nil)
            // Ligne ouverte : la toucher la referme
            .overlay { if ouvert { Color.clear.contentShape(Rectangle()).onTapGesture { ouvert = false }.accessibilityHidden(true) } }
            .modifier(Decalage(r: r, teinte: teinte))
            .background(alignment: .trailing) {
                Boutons(r: r, actions: actions, rond: rond, ecart: Self.ecart, nomme: nomme, flottant: flottant)
            }
            .onGeometryChange(for: CGSize.self, of: \.size) { taille = $0 }
            .modifier(Tirer(suivre: suivre, lacher: lacher))
            // Au lâcher, la ligne est déjà partie avec l'élan du doigt
            .onChange(of: ouvert) { if lachee { lachee = false } else if depart == nil { poser() } }
    }

    private func suivre(_ dx: CGFloat) {
        if depart == nil {
            // La ligne part de sous le doigt : pas de saut des premiers points
            depart = (r.x, dx)
            Haptics.preparerCran()
        }
        guard let depart else { return }
        let voulu = depart.x + dx - depart.doigt, cran = taille.width * RessortLigne.seuil
        // Passé le cran, la ligne résiste : on sent qu'on est au bout
        r.suivre(voulu > 0 ? RessortLigne.elastique(voulu, max: 60) : -voulu > cran ? -cran - RessortLigne.elastique(-voulu - cran, max: 26) : voulu)
        let p = -voulu > (plein ? cran - 8 : cran)
        if p != plein { plein = p; Haptics.cran(p); r.passer(p) }
    }

    /// Doigt levé, avec son élan ; nil : le système a repris le geste (appel, défilement), la ligne se remet en place
    private func lacher(_ elan: CGFloat?) {
        guard depart != nil else { return }
        depart = nil
        guard let elan else { return poser() }
        if plein {
            // Comme toucher le bouton : la ligne revient à côté, sous la question
            ouvert = true
            poser()
            actions[actions.count - 1].faire()
            return
        }
        // L'élan compte : un petit geste vif suffit
        let ouvre = r.x + elan * 0.14 < -largeur / 2
        lachee = ouvre != ouvert
        ouvert = ouvre
        poser(elan, ouvre)
    }

    private func poser(_ elan: CGFloat = 0, _ ouvre: Bool? = nil) {
        depart = nil; plein = false
        if ouvre ?? ouvert { r.aller(-largeur, vitesse: elan, reponse: 0.4, frein: 0.72) } else { r.aller(0, vitesse: elan, reponse: 0.38, frein: 0.82) }
    }
}

/// Le doigt sur la ligne. Un geste vertical n'est jamais pris : il reste à la page, qui défile
private struct Tirer: ViewModifier {
    let suivre: (CGFloat) -> Void
    let lacher: (CGFloat?) -> Void
    @GestureState private var tenu = false
    @State private var vertical = false

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.gesture(GesteHorizontal(suivre: suivre, lacher: lacher))
        } else {
            content
                .simultaneousGesture(DragGesture(minimumDistance: 10, coordinateSpace: .global)
                    .updating($tenu) { _, t, _ in t = true }
                    .onChanged { v in
                        if abs(v.translation.width) <= abs(v.translation.height) * 1.3, !vertical { vertical = true }
                        if !vertical { suivre(v.translation.width) }
                    }
                    .onEnded { v in vertical = false; lacher(v.velocity.width) })
                .onChange(of: tenu) { _, t in if !t { DispatchQueue.main.async { vertical = false; lacher(nil) } } }
        }
    }
}

/// Le geste d'UIKit : celui de SwiftUI, posé dans une page qui défile, la figeait après un glissement
@available(iOS 18, *)
private struct GesteHorizontal: UIGestureRecognizerRepresentable {
    let suivre: (CGFloat) -> Void
    let lacher: (CGFloat?) -> Void

    final class Arbitre: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let p = g as? UIPanGestureRecognizer else { return false }
            let v = p.velocity(in: nil)
            return abs(v.x) > abs(v.y) * 1.3
        }
        /// Avec les boutons de la ligne, oui ; avec le défilement, non : un seul des deux
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith autre: UIGestureRecognizer) -> Bool {
            !(autre is UIPanGestureRecognizer)
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Arbitre { Arbitre() }
    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let p = UIPanGestureRecognizer()
        p.maximumNumberOfTouches = 1
        p.delegate = context.coordinator
        return p
    }
    func handleUIGestureRecognizerAction(_ p: UIPanGestureRecognizer, context: Context) {
        switch p.state {
        case .began, .changed: suivre(p.translation(in: nil).x)
        case .ended: lacher(p.velocity(in: nil).x)
        case .cancelled, .failed: lacher(nil)
        default: break
        }
    }
}

/// La ligne décalée ; en se détachant, elle se teinte et s'arrondit
private struct Decalage: ViewModifier {
    let r: RessortLigne
    let teinte: Bool
    func body(content: Content) -> some View {
        let q = min(1, abs(r.vue) / 24)
        content
            .background { if teinte { RoundedRectangle(cornerRadius: 24 * q, style: .continuous).fill(Color(hex: 0xEAEAE6)).opacity(q) } }
            .offset(x: r.vue)
    }
}

/// Les boutons découverts : ils grossissent, s'allongent avec la ligne ; passé le cran, le principal prend toute la place
private struct Boutons: View {
    let r: RessortLigne
    let actions: [ActionGlissee]
    let rond: CGFloat, ecart: CGFloat
    let nomme: Bool, flottant: Bool

    var body: some View {
        let vue: CGFloat = r.vue
        let place: CGFloat = max(0, -vue - ecart * 2)
        let n: CGFloat = CGFloat(actions.count)
        let vides: CGFloat = ecart * (n - 1)
        // Passage du cran, avec et sans son petit rebond
        let c: CGFloat = min(1.1, max(0, r.cran)), c1: CGFloat = min(1, c)
        let chacun: CGFloat = max(rond, (place - vides) / n)
        let grand: CGFloat = chacun + (max(rond, place) - chacun) * c1
        let venue: CGFloat = min(1, place / (n * rond + vides))
        if place > 0 {
            HStack(spacing: ecart * (1 - c1)) {
                ForEach(actions, id: \.id) { a in
                    let principal = a.id == actions.last?.id
                    bouton(a, large: principal ? grand : chacun * (1 - c1), cran: principal ? c : 0)
                        .opacity(principal ? 1 : 1 - c1)
                }
            }
            .scaleEffect(0.35 + 0.65 * venue, anchor: .trailing)
            .opacity(min(1, venue * 1.25))
            .padding(.trailing, ecart)
            .fixedSize()
        }
    }

    private func bouton(_ a: ActionGlissee, large: CGFloat, cran: CGFloat) -> some View {
        let l: CGFloat = max(0, large), decale: CGFloat = (rond - large) / 2 * cran, visible: CGFloat = max(0, 1 - cran * 1.5)
        return Button(action: a.faire) {
            VStack(spacing: 3) {
                Image(systemName: a.icone).font(Font.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                    .scaleEffect(1 + 0.12 * cran)
                    // Passé le cran, l'icône rejoint le doigt
                    .offset(x: decale)
                    .frame(width: l, height: rond).background(Capsule().fill(a.couleur))
                if nomme {
                    Text(a.nom).font(Font.system(size: 12)).foregroundStyle(flottant ? T.ink : T.sub).lineLimit(1).fixedSize()
                        .padding(.horizontal, flottant ? 6 : 0).background { if flottant { Capsule().fill(T.bg.opacity(0.9)) } }
                        .frame(width: l).opacity(visible)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(Nu())
        .accessibilityLabel(Text(a.nom))
        .accessibilityIdentifier(a.id)
    }
}

/// Bouton sans habillage : contrairement à `.plain`, il ne pâlit pas quand la ligne glisse
struct Nu: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.6 : 1) }
}

/// Ne coupe qu'en hauteur : la ligne qu'on glisse sort de la carte jusqu'au bord de l'écran
struct EnHauteur: Shape {
    func path(in rect: CGRect) -> Path { Path(rect.insetBy(dx: -80, dy: 0)) }
}
