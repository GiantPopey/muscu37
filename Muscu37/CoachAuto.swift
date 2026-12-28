import Foundation
import Observation
import UIKit

/// Séries automatiques en 3/7 : étalonnage, décompte, répétitions comptées
extension CoachEngine {
    // MARK: Séries automatiques (3/7)

    func beginSeries(lead: Bool, change: Bool = false) {
        changement = change && !lead
        if lead || change { leadIn = Date().addingTimeInterval(lead ? Self.decompte : Self.changeCote) } else { startAuto() }
    }

    /// Un côté à la fois : la voix dit par quel côté on commence, puis chaque changement.
    /// Série automatique qui part tout de suite : le côté est dit avec la première répétition (voir startAuto)
    func annonceCote(_ s: Step) {
        guard let c = s.cote, !autoWork else { return }
        let m = P.membre(s.ex, c)
        let premiere = !steps[..<at].contains { $0.work && !$0.warm && $0.ex == s.ex }
        SoundKit.shared.say(premiere ? String(localized: "On commence par \(m)") : String(localized: "Maintenant, \(m)"))
    }

    func startAuto() {
        guard let s = step, s.work, let n = s.reps else { return }
        let d = Tempo.duree(s.ex, reps: n)
        restTotal = d
        prevue = (d, Tempo.connu(s.ex))
        end = Date().addingTimeInterval(d)
        paused = nil
        autoWork = true
        seriesStart = Date()
        seriesPaused = 0
        lastRep = 0
        // Après un repos, la série repart sans décompte : le côté est annoncé avec le compte
        SoundKit.shared.say((s.cote == .gauche && !leadFini ? P.membre(s.ex, .gauche) + ", " : "") + compte(n))
        leadFini = false
        restartMarkClock()
        persist()
    }

    /// Étalonnage : « Démarrer » → 3 s, puis la série à ton rythme jusqu'à « Fait »
    func calibStart() {
        guard calibWait else { return }
        calibWait = false
        calibrating = true
        leadIn = Date().addingTimeInterval(Self.decompte)
    }

    /// Étalonnage : « Passer » → la série part en automatique au tempo par défaut
    func calibSkip() {
        guard calibWait else { return }
        calibWait = false
        beginSeries(lead: true)
    }

    /// Toucher l'écran pendant le décompte : la série part tout de suite
    func skipLead() { if leadIn != nil { leadIn = Date() } }

    /// « Je n'y arrive plus » : l'étape s'arrête ; la fiche de fin propose le résultat d'après les séries finies
    func stopStep() {
        if let p = pauseStart { addPaused(Date().timeIntervalSince(p)) }
        pauseStart = nil
        closeMark(done: false)
        autoWork = false
        leadIn = nil
        end = nil
        paused = nil
        at = steps.count
        enter(keepEnd: false)
    }

    /// L'option « Auto » vient de changer (coach ou réglages)
    func autoChanged() {
        guard let s = step, s.work else { return }
        if autoStep {
            if !autoWork && leadIn == nil && !calibWait {
                if Tempo.vierge { calibWait = true } else { beginSeries(lead: true) }
            }
        } else {
            autoWork = false; calibWait = false; leadIn = nil; calibrating = false
            end = nil; paused = nil
            persist()
        }
    }

    func tickAuto(_ s: Step) {
        if let l = leadIn {
            guard Date() >= l else { return }
            leadIn = nil
            leadFini = true
            changement = false
            if calibrating {
                seriesStart = Date()
                restartMarkClock()
            } else if let p = paused {
                // Fin du décompte de reprise : la série repart là où elle était
                end = Date().addingTimeInterval(p)
                paused = nil
                if let ps = pauseStart { seriesPaused += Date().timeIntervalSince(ps); addPaused(Date().timeIntervalSince(ps)) }
                pauseStart = nil
            } else {
                startAuto()
            }
            Haptics.tap()
            return
        }
        guard autoWork, paused == nil, let e = end, let n = s.reps else { return }
        let left = e.timeIntervalSinceNow
        let per = restTotal / Double(n)
        let done = min(n, Int(max(0, restTotal - left) / per))
        if done > lastRep {
            lastRep = done
            if done < n { SoundKit.shared.say(compte(n - done)) }
        }
        if left <= 0 {
            Haptics.alert(sound: false)
            advance(seule: true)
        }
    }

    /// Répétitions finies (affichage « Encore 2 »)
    func repsDone(_ now: Date = Date()) -> Int {
        guard autoWork, let n = step?.reps, n > 0, restTotal > 0 else { return 0 }
        return min(n, Int(max(0, restTotal - remaining(now)) / (restTotal / Double(n))))
    }

    /// Série 3/7 terminée : un échantillon de tempo de plus.
    /// Finie toute seule, elle n'apprend rien du vrai rythme : comptée seulement la première fois ou après « +5 s ».
    func noteTempo(seule: Bool = false) {
        guard !free, let s = step, s.work, !s.warm, let n = s.reps, let st = seriesStart,
              leadIn == nil, !calibWait else { return }
        if seule {
            if !prevue.connu || restTotal > prevue.duree + 1 { Tempo.noter(s.ex, secondes: restTotal, reps: n) }
            return
        }
        var pausedNow = seriesPaused
        if autoWork, paused != nil, let ps = pauseStart { pausedNow += Date().timeIntervalSince(ps) }
        Tempo.noter(s.ex, secondes: Date().timeIntervalSince(st) - pausedNow, reps: n)
    }
}
