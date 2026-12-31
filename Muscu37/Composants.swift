import SwiftUI
import UIKit

/// Briques communes des pages (2.20, planche 61) : état d'un résultat, étiquette, bouton blanc, croix, retour en glissant

/// Rond d'un résultat, le même partout : vert et coche, jaune et trait, gris et croix, ou le numéro de l'étape
struct RondEtat: View {
    enum Etat: Equatable { case fait, partie, non, suivante(Int), aFaire(Int) }
    let etat: Etat
    var cote: CGFloat = 26

    var body: some View {
        ZStack {
            switch etat {
            case .fait: fond(T.ok); icone("checkmark", .white)
            case .partie: fond(Color(hex: 0xF6C445)); icone("minus", T.ink)
            case .non: fond(Color(hex: 0xDADAD5)); icone("xmark", T.ink)
            case .suivante(let n): fond(T.accent); numero(n, .white)
            case .aFaire(let n): Circle().strokeBorder(Color(hex: 0xCFCFCA), lineWidth: 2); numero(n, T.sub)
            }
        }
        .frame(width: cote, height: cote)
        .accessibilityHidden(true)
    }
    private func fond(_ c: Color) -> some View { Circle().fill(c) }
    private func icone(_ n: String, _ c: Color) -> some View { Image(systemName: n).font(.system(size: cote * 0.46, weight: .heavy)).foregroundStyle(c) }
    private func numero(_ n: Int, _ c: Color) -> some View { Text(verbatim: "\(n)").font(.system(size: cote * 0.52, weight: .heavy)).foregroundStyle(c) }

    /// Résultat enregistré (`ok`, `part`, `skip`)
    static func resultat(_ r: String) -> Etat { r == "ok" ? .fait : r == "part" ? .partie : .non }
}

/// Petite étiquette sur fond pâle (« Semaine A », « Non compté »)
struct Etiquette: View {
    let texte: String
    var encre = T.ink
    var fond = T.line
    init(_ texte: String, encre: Color = T.ink, fond: Color = T.line) { self.texte = texte; self.encre = encre; self.fond = fond }
    var body: some View {
        Text(texte).font(.caption.weight(.bold)).foregroundStyle(encre).lineLimit(1).fixedSize()
            .padding(.horizontal, 9).padding(.vertical, 3).background(Capsule().fill(fond))
    }
}

/// Bouton secondaire blanc, posé sur le fond gris (« Je n'y arrive plus », « +5 s »)
struct BoutonBlanc: ButtonStyle {
    var hauteur: CGFloat = 48
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.bold)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: hauteur)
            .background(Capsule().fill(T.card))
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

extension View {
    /// Croix en haut à droite : la même partout où il n'y a rien à enregistrer
    func croix(_ fermer: @escaping () -> Void) -> some View {
        toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(action: fermer) { Image(systemName: "xmark").font(.body.weight(.semibold)) }
                    .tint(T.ink).accessibilityLabel(Text("Fermer")).accessibilityIdentifier("fermer")
            }
        }
    }

    /// Glisser vers la droite, n'importe où dans la page : comme la croix. À poser sur la première page d'une fenêtre, dans sa pile de navigation :
    /// les pages poussées ont déjà le retour d'iOS. Jamais dans le coach ni le guide.
    func retourGlisse(_ actif: Bool = true) -> some View { modifier(RetourGlisse(actif: actif)) }
}

private struct RetourGlisse: ViewModifier {
    let actif: Bool
    @Environment(\.dismiss) private var fermer
    @State private var dx: CGFloat = 0

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.offset(x: dx).gesture(GesteRetour(actif: actif) { t in
                // La page résiste sous le doigt : elle suit d'un tiers, puis se ferme
                dx = min(60, t / 3)
            } lacher: { t, v in
                if Geste.ferme(t, vitesse: v) { Haptics.tap(); fermer() }
                withAnimation(.snappy) { dx = 0 }
            })
        } else {
            content
        }
    }
}

@available(iOS 18, *)
private struct GesteRetour: UIGestureRecognizerRepresentable {
    let actif: Bool
    let suivre: (CGFloat) -> Void
    let lacher: (CGFloat, CGFloat) -> Void

    final class Arbitre: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let p = g as? UIPanGestureRecognizer else { return false }
            let v = p.velocity(in: nil)
            return v.x > 0 && v.x > abs(v.y) * 1.3
        }
        /// Un interrupteur, un curseur ou une zone qui défile en largeur garde son geste
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var v = touch.view
            while let u = v {
                if u is UISwitch || u is UISlider || u is UISegmentedControl || u is UITextField { return false }
                if let s = u as? UIScrollView, s.contentSize.width > s.bounds.width + 1 { return false }
                v = u.superview
            }
            return true
        }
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
    func updateUIGestureRecognizer(_ p: UIPanGestureRecognizer, context: Context) { p.isEnabled = actif }
    func handleUIGestureRecognizerAction(_ p: UIPanGestureRecognizer, context: Context) {
        let t = max(0, p.translation(in: nil).x)
        switch p.state {
        case .began, .changed: suivre(t)
        case .ended: lacher(t, p.velocity(in: nil).x)
        case .cancelled, .failed: lacher(0, 0)
        default: break
        }
    }
}
