import SwiftUI
import UIKit

/// Décisions des bords et des glissements, sans écran (testées dans CoachGestesTests)
enum Geste {
    /// Un doigt qui bouge de 16 pt au plus reste un toucher
    static func toucher(_ t: CGSize) -> Bool { hypot(t.width, t.height) <= 16 }
    /// Le doigt bouge : vrai si la page doit le suivre
    static func suit(_ t: CGSize, sens: inout Bool?) -> Bool {
        // Nouveau geste : on oublie le sens d'un geste précédent interrompu (sinon les touchers suivants passaient pour des glissements)
        if t == .zero { sens = nil }
        return abs(t.width) > 16 || abs(t.height) > 16 || sens != nil
    }
    /// Changer de page (vrai), réduire (faux) ; nil : le pouce part vers le haut ou en biais, on attend de voir
    static func horizontal(_ t: CGSize) -> Bool? { abs(t.width) > abs(t.height) ? true : t.height > abs(t.width) * 1.5 ? false : nil }
    /// Glissement assez long, ou lancé assez vite, pour changer de page
    static func tourne(_ t: CGSize, prevu: CGSize) -> Bool { abs(t.width) > 110 || (abs(t.width) > 50 && abs(prevu.width) > 200) }
    /// Glisser vers la droite pour revenir à la page précédente : assez loin, ou lancé assez vite
    static func ferme(_ t: CGFloat, vitesse v: CGFloat) -> Bool { t > 110 || (t > 30 && v > 600) }
    /// … pour réduire le coach
    static func reduit(_ drag: CGFloat, prevu: CGSize) -> Bool { drag > 140 || prevu.height > 400 }

    /// Toucher un bord : vrai si la page tourne maintenant. Pendant qu'une page tourne (depuis `depuis` secondes), le toucher attend dans la file.
    static func accepte(_ forward: Bool, enCours: inout Bool, depuis: TimeInterval, file: inout [Bool], possible: Bool) -> Bool {
        // Une page tourne en 0,16 s : au-delà d'une demi-seconde, l'état est considéré comme bloqué et remis à zéro
        if enCours && depuis > 0.5 { enCours = false; file = [] }
        if enCours { file.append(forward); return false }
        return possible
    }
    /// Toucher suivant de la file : un toucher sans page possible est sauté, pas toute la file
    static func suivant(_ file: inout [Bool], possible: (Bool) -> Bool) -> Bool? {
        while !file.isEmpty {
            let f = file.removeFirst()
            if possible(f) { return f }
        }
        return nil
    }
}

extension CoachEngine {
    /// Page d'arrivée : en avant, comme « Fait » / « Passer » (les repos ne sont jamais sautés en silence) ; en arrière, la page précédente.
    /// Après la dernière page, l'étape se termine : le ressenti s'ouvre, sans compter la série passée
    func target(forward: Bool) -> Int? {
        guard active else { return nil }
        // Vélo : un doigt qui frôle le bord n'arrête pas le minuteur, « Terminer le vélo » le fait
        if forward { return at + 1 < steps.count || (at < steps.count && step?.isSegment != true) ? at + 1 : nil }
        return at > 0 ? at - 1 : nil
    }
    /// Change de page depuis un bord ou un glissement (la série sautée n'est pas comptée)
    /// Touchers rapides : ceux en attente s'arrêtent à la dernière page, ils ne terminent pas l'étape
    func suite(_ forward: Bool) -> Bool { target(forward: forward).map { $0 < steps.count } ?? false }
    func tourner(forward: Bool) {
        if forward { advance(timed: false) } else if let i = target(forward: false) { jump(to: i) }
    }
}

/// Tourner les pages du coach : bords, glissements, touchers rapides
extension CoachView {
    /// 0 → 1 à mesure qu'on écarte la page
    var progress: CGFloat { min(abs(dx) / 260, 1) }

    func target(forward: Bool) -> Int? { engine.target(forward: forward) }

    /// Change de page : la page actuelle part en s'inclinant, la suivante arrive depuis la profondeur
    func turn(forward: Bool) {
        turning = true
        turnStart = Date()
        Haptics.tap()
        withAnimation(.easeIn(duration: 0.16)) { dx = forward ? -520 : 520 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            var t = Transaction(); t.disablesAnimations = true
            withTransaction(t) {
                engine.tourner(forward: forward)
                dx = 0
                enter = 0.92
            }
            withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) { enter = 1 }
            turning = false
            if !engine.active { queued = [] }
            // Touchers faits pendant l'animation : on les rejoue un par un
            // Une file et non un compteur : droite puis gauche ne s'annulent plus
            if let f = Geste.suivant(&queued, possible: engine.suite) { turn(forward: f) }
        }
    }

    /// Glisser la page : à gauche ou à droite pour changer de page, vers le bas pour réduire le coach
    func dragChanged(_ v: DragGesture.Value) {
        guard !engine.free else { return }
        // Le sens est fixé au début du geste : horizontal (changer de page) ou vers le bas (réduire)
        if horizontal == nil { horizontal = Geste.horizontal(v.translation) }
        if horizontal == true {
            // La page d'avant finit de tourner : elle garde son mouvement, le lâcher comptera quand même
            guard !turning else { return }
            // Pas de page avant la première / après la dernière : résistance
            let can = target(forward: v.translation.width < 0) != nil
            dx = can ? v.translation.width : v.translation.width / 4
        } else if horizontal == false {
            drag = max(0, v.translation.height)
        }
    }

    func dragEnded(_ v: DragGesture.Value) {
        guard !engine.free else { return }
        let w = v.translation.width
        // On peut rebrousser chemin : en dessous du seuil, la page revient en place
        if horizontal == true, Geste.tourne(v.translation, prevu: v.predictedEndTranslation), turning || target(forward: w < 0) != nil {
            horizontal = nil
            edgeTap(forward: w < 0)
        } else {
            if horizontal == false, Geste.reduit(drag, prevu: v.predictedEndTranslation) { engine.minimized = true }
            oublierGeste()
        }
    }

    /// Fin d'un geste sans changement de page, ou geste interrompu : tout revient en place
    func oublierGeste() {
        horizontal = nil
        if dx != 0, !turning { withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { dx = 0 } }
        if drag != 0 { withAnimation(.snappy) { drag = 0 } }
    }

    /// Toucher un bord : tourne la page. Pendant qu'une page tourne, le toucher suivant attend son tour au lieu d'être perdu.
    func edgeTap(forward: Bool) {
        if Geste.accepte(forward, enCours: &turning, depuis: Date().timeIntervalSince(turnStart), file: &queued,
                         possible: target(forward: forward) != nil) { turn(forward: forward) }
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
                        if Geste.suit(v.translation, sens: &horizontal) { dragChanged(v) }
                    }
                    .onEnded { v in
                        // Toucher ou glissement : décidé par ce geste-ci seulement
                        if Geste.toucher(v.translation) {
                            oublierGeste()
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
