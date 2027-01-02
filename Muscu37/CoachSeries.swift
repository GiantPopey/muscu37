import Foundation

/// Aller à une série, la refaire, savoir où l'on en est
extension CoachEngine {
    /// Va directement à une série de l'étape, en avant ou en arrière.
    /// La série en cours n'est pas comptée ; celles déjà finies le restent (refaites, elles ne comptent qu'une fois).
    func jump(to i: Int) {
        guard i >= 0, i < steps.count, i != at else { return }
        if let p = pauseStart { addPaused(Date().timeIntervalSince(p)) }
        pauseStart = nil
        closeMark(done: false)
        end = nil
        paused = nil
        at = i
        needLead = true
        passee = true; coteDit = nil
        enter(keepEnd: false)
    }

    /// Séries de l'étape (échauffement compris), sans les repos
    var seriesIndices: [Int] { steps.indices.filter { steps[$0].work || steps[$0].warm || steps[$0].isSegment } }
    /// Série en cours ; pendant un repos, c'est la série qui suit (celle d'avant est faite)
    var currentSeries: Int {
        let w = seriesIndices
        if isRest, let s = step, !s.warm, !s.isSegment { return w.first { $0 > at } ?? (w.last ?? 0) + 1 }
        return w.last { $0 <= at } ?? 0
    }

    /// Série du cycle 3-4-5-6-7 en cours avec ce nombre de répétitions (même exercice, la plus proche)
    func cycleStep(reps r: Int) -> Int? {
        guard let s = step, s.work else { return nil }
        let near = steps.indices.filter { i in
            abs(i - at) <= 14 && steps[i].work && steps[i].ex == s.ex && steps[i].label.hasPrefix("\(r) ")
        }
        return near.min { abs($0 - at) < abs($1 - at) }
    }

    /// Recommence la série en cours depuis le début (elle ne compte qu'une fois)
    func restart() {
        let works = steps.indices.filter { steps[$0].work || steps[$0].warm }
        guard let i = works.last(where: { $0 <= at }) else { return }
        if let p = pauseStart { addPaused(Date().timeIntervalSince(p)) }
        pauseStart = nil
        closeMark(done: false)
        end = nil
        paused = nil
        at = i
        needLead = true
        coteDit = nil
        enter(keepEnd: false)
    }
}
