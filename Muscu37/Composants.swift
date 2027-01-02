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
    private func icone(_ n: String, _ c: Color) -> some View { Image(systemName: n).font(.system(size: cote * 0.46, weight: .medium)).foregroundStyle(c) }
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

/// Choix dans une capsule grise, celui montré en blanc (planches 73 à 75). Chaque choix porte l'identifiant `id-0`, `id-1`
struct Segments<V: Hashable>: View {
    let id: String
    let choix: [(valeur: V, nom: String)]
    @Binding var valeur: V
    var body: some View {
        HStack(spacing: 0) {
            ForEach(choix.indices, id: \.self) { i in
                let c = choix[i], ici = c.valeur == valeur
                Button { withAnimation(.snappy) { valeur = c.valeur } } label: {
                    Text(c.nom).font(.subheadline.weight(.semibold)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 32).background(Capsule().fill(ici ? T.card : .clear)).contentShape(Rectangle().inset(by: -3))
                }
                .buttonStyle(Nu()).accessibilityAddTraits(ici ? .isSelected : []).accessibilityIdentifier("\(id)-\(i)")
            }
        }
        .padding(3).background(Capsule().fill(Color(hex: 0xE6E7E2)))
    }
}

extension View {
    /// Croix en haut à droite : la même partout où il n'y a rien à enregistrer
    func croix(_ fermer: @escaping () -> Void) -> some View {
        toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(action: fermer) { Image(systemName: "xmark").font(.system(size: 14, weight: .medium)) }
                    .tint(T.ink).accessibilityLabel(Text("Fermer")).accessibilityIdentifier("fermer")
            }
        }
    }

    /// Glisser vers la droite, n'importe où dans la page : comme la croix. À poser sur la première page d'une fenêtre, dans sa pile de navigation :
    /// les pages poussées ont déjà le retour d'iOS. Jamais dans le coach ni le guide.
    /// `demander` : la page a des changements, on pose la question au lieu de fermer.
    func retourGlisse(_ actif: Bool = true, demander: (() -> Void)? = nil) -> some View { modifier(RetourGlisse(actif: actif, demander: demander)) }

    /// Fenêtre à enregistrer : la fermer (bouton, ou glisser vers la droite) demande d'abord s'il y a des changements à perdre.
    /// `annuler` : « Annuler » à gauche au lieu de la croix
    func formulaire(modifie: Bool, annuler: Bool = false) -> some View { modifier(Formulaire(modifie: modifie, annuler: annuler)) }
}

private struct Formulaire: ViewModifier {
    let modifie: Bool, annuler: Bool
    @Environment(\.dismiss) private var fermer
    @State private var demande = false

    func body(content: Content) -> some View {
        bouton(content)
            .retourGlisse(demander: modifie ? { demande = true } : nil)
            .interactiveDismissDisabled(modifie)
            .alert("Quitter sans enregistrer ?", isPresented: $demande) {
                Button("Quitter", role: .destructive) { fermer() }
                Button("Continuer", role: .cancel) {}
            } message: { Text("Tes changements seront perdus.") }
    }
    private func quitter() { if modifie { demande = true } else { fermer() } }
    @ViewBuilder private func bouton(_ c: Content) -> some View {
        if annuler { c.toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler", action: quitter).tint(T.ink).accessibilityIdentifier("annuler-formulaire") } } } else { c.croix(quitter) }
    }
}

/// « − 4,5 s + » dans une capsule grise
struct Pas<V: Strideable>: View {
    let nom: LocalizedStringKey
    @Binding var valeur: V
    let bornes: ClosedRange<V>
    let cran: V.Stride
    let texte: String
    /// La valeur porte l'identifiant, les boutons ajoutent « -moins » et « -plus »
    let id: String

    var body: some View {
        HStack(spacing: 0) {
            bouton("minus", "Diminuer", valeur.advanced(by: -cran)).accessibilityIdentifier(id + "-moins")
            Text(texte).font(.callout.weight(.bold)).monospacedDigit().foregroundStyle(T.ink).lineLimit(1).fixedSize().frame(minWidth: 40)
                .accessibilityIdentifier(id)
            bouton("plus", "Augmenter", valeur.advanced(by: cran)).accessibilityIdentifier(id + "-plus")
        }
        .background(Capsule().fill(Color(hex: 0xF1F1EE)))
    }
    private func bouton(_ icone: String, _ action: LocalizedStringKey, _ v: V) -> some View {
        Button { Haptics.tap(); valeur = v } label: {
            Image(systemName: icone).font(.footnote.weight(.heavy)).foregroundStyle(T.ink).opacity(bornes.contains(v) ? 1 : 0.3)
                .frame(width: 40, height: 38).contentShape(Rectangle().inset(by: -4))
        }
        .buttonStyle(.borderless).disabled(!bornes.contains(v))
        .accessibilityLabel(Text(action) + Text(verbatim: ", ") + Text(nom))
    }
}

/// Grand titre d'une fenêtre : une ligne grise, le titre, une phrase. À la hauteur de la croix, quand il y en a une
struct TitreFenetre: View {
    let avant: String, titre: String, texte: String
    var croix = true
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(avant).font(.callout.weight(.medium)).foregroundStyle(T.sub)
            Text(titre).font(.largeTitle.weight(.heavy)).foregroundStyle(T.ink).accessibilityAddTraits(.isHeader)
                .padding(.trailing, croix ? 56 : 0)
            Text(texte).font(.callout).foregroundStyle(T.sub).padding(.top, 4)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4).padding(.top, croix ? -40 : 16)
    }
}

private struct RetourGlisse: ViewModifier {
    let actif: Bool
    let demander: (() -> Void)?
    @Environment(\.dismiss) private var fermer
    @State private var dx: CGFloat = 0

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            // Un glissement parti d'un bouton ne le touche pas
            content.disabled(dx > 0).offset(x: dx).gesture(GesteRetour(actif: actif) { t in
                // La page résiste sous le doigt : elle suit d'un tiers, puis se ferme
                dx = min(60, t / 3)
            } lacher: { t, v in
                if Geste.ferme(t, vitesse: v) { Haptics.tap(); if let demander { demander() } else { fermer() } }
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
