import SwiftUI
import UIKit

/// Tourner les pages du coach : bords, glissements, touchers rapides
extension CoachView {
    /// 0 → 1 à mesure qu'on écarte la page
    var progress: CGFloat { min(abs(dx) / 260, 1) }

    /// Page d'arrivée : en avant, comme « Fait » / « Passer » (les repos ne sont jamais sautés en silence) ; en arrière, la page précédente
    func target(forward: Bool) -> Int? {
        if forward {
            return engine.at + 1 < engine.steps.count ? engine.at + 1 : nil
        }
        return engine.at > 0 ? engine.at - 1 : nil
    }

    /// Change de page : la page actuelle part en s'inclinant, la suivante arrive depuis la profondeur
    func turn(forward: Bool) {
        turning = true
        turnStart = Date()
        Haptics.tap()
        withAnimation(.easeIn(duration: 0.16)) { dx = forward ? -520 : 520 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            var t = Transaction(); t.disablesAnimations = true
            withTransaction(t) {
                if forward { engine.advance(timed: false) }
                else if let i = target(forward: false) { engine.jump(to: i) }
                dx = 0
                enter = 0.92
            }
            withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) { enter = 1 }
            turning = false
            // Touchers faits pendant l'animation : on les rejoue un par un
            // Une file et non un compteur : droite puis gauche ne s'annulent plus ; un toucher sans page possible est sauté, pas toute la file
            while let f = queued.first {
                queued.removeFirst()
                if target(forward: f) != nil { turn(forward: f); break }
            }
        }
    }

    /// Glisser la page : à gauche ou à droite pour changer de page, vers le bas pour réduire le coach
    func dragChanged(_ v: DragGesture.Value) {
        guard !engine.free else { return }
        // Le sens est fixé au début du geste : horizontal (changer de page) ou vers le bas (réduire)
        if horizontal == nil { horizontal = abs(v.translation.width) > abs(v.translation.height) }
        if horizontal == true {
            // Pas de page avant la première / après la dernière : résistance
            let can = target(forward: v.translation.width < 0) != nil
            dx = can ? v.translation.width : v.translation.width / 4
        } else if v.translation.height > 0 {
            drag = v.translation.height
        }
    }

    func dragEnded(_ v: DragGesture.Value) {
        defer { horizontal = nil }
        guard !engine.free else { return }
        if horizontal == true {
            let w = v.translation.width, pw = v.predictedEndTranslation.width
            // On peut rebrousser chemin : en dessous du seuil, la page revient en place
            if (abs(w) > 110 || abs(pw) > 260) && target(forward: w < 0) != nil {
                turn(forward: w < 0)
            } else {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { dx = 0 }
            }
        } else if horizontal == false {
            if drag > 140 || v.predictedEndTranslation.height > 400 { engine.minimized = true }
            withAnimation(.snappy) { drag = 0 }
        }
    }

    /// Toucher un bord : tourne la page. Pendant qu'une page tourne, le toucher suivant attend son tour au lieu d'être perdu.
    func edgeTap(forward: Bool) {
        // Une page tourne en 0,16 s : au-delà d'une demi-seconde, l'état est considéré comme bloqué et remis à zéro
        if turning && Date().timeIntervalSince(turnStart) > 0.5 { turning = false; queued = [] }
        if turning { queued.append(forward); return }
        guard target(forward: forward) != nil else { return }
        turn(forward: forward)
    }

    /// Bande invisible le long d'un bord : un toucher tourne la page, un glissement qui y commence déplace la page
    func edge(forward: Bool) -> some View {
        // Bande de 56 pt le long du bord. Le geste part dès que le doigt se pose :
        // un toucher qui bouge un peu (moins de 16 pt) reste un toucher, au-delà c'est un glissement de page.
        Color.clear
            .frame(width: 56)
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .onChanged { v in
                        // Nouveau geste : on oublie le sens d'un geste précédent interrompu (sinon les touchers suivants passaient pour des glissements)
                        if v.translation == .zero { horizontal = nil }
                        if abs(v.translation.width) > 16 || abs(v.translation.height) > 16 || horizontal != nil { dragChanged(v) }
                    }
                    .onEnded { v in
                        // Toucher ou glissement : décidé par ce geste-ci seulement
                        if hypot(v.translation.width, v.translation.height) <= 16 {
                            horizontal = nil
                            if dx != 0 { withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { dx = 0 } }
                            edgeTap(forward: forward)
                        } else {
                            dragEnded(v)
                        }
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(forward ? Text("Page suivante") : Text("Page précédente"))
            .accessibilityValue(Text(verbatim: "\(engine.at)"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { edgeTap(forward: forward) }
            .accessibilityIdentifier(forward ? "bord-suivant" : "bord-precedent")
    }
}
