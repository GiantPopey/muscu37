import Foundation
import ActivityKit
import Observation
import UIKit

/// Écran verrouillé (Live Activity)
extension CoachEngine {
    // MARK: Live Activity

    func state() -> CoachAttributes.ContentState {
        let rest = isRest
        let next = nextWork.map { String(localized: "Ensuite : ") + "\(P.name($0.ex)) · \($0.label)" } ?? (free ? "" : String(localized: "Fin de l'étape"))
        return CoachAttributes.ContentState(
            rest: rest,
            title: rest ? (free ? String(localized: "Minuteur") : (step.map { $0.warm || $0.isSegment } == true ? step?.label ?? "" : String(localized: "Repos"))) : P.name(step?.ex ?? ""),
            detail: rest ? next : (step?.label ?? ""),
            end: paused == nil ? end : nil,
            paused: paused,
            total: max(restTotal, 1),
            step: min(at + 1, steps.count),
            steps: steps.count,
            up: inWarmup ? true : nil)
    }

    func adoptActivity() {
        if activity == nil { activity = Activity<CoachAttributes>.activities.first }
    }

    func updateActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled, !Store.isUITest else { return }
        let content = ActivityContent(state: state(), staleDate: nil)
        if let a = activity {
            Task { await a.update(content) }
        } else {
            activity = try? Activity.request(attributes: CoachAttributes(name: title), content: content, pushType: nil)
        }
    }

    func endActivity() {
        let all = Activity<CoachAttributes>.activities
        activity = nil
        Task {
            for a in all { await a.end(nil, dismissalPolicy: .immediate) }
        }
    }

    /// Au lancement : ferme les Live Activities orphelines d'une session précédente
    func cleanUpActivities() {
        guard !active else { return }
        endActivity()
    }
}
