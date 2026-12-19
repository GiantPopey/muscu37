import Foundation
import ActivityKit
import AppIntents

/// Données partagées entre l'app et l'extension Live Activity (écran verrouillé, Dynamic Island, StandBy).
struct CoachAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var rest: Bool
        var title: String
        var detail: String
        /// Fin du repos en cours (nil si en pause ou pendant une série)
        var end: Date?
        /// Secondes restantes, figées pendant une pause
        var paused: Double?
        var total: Double
        var step: Int
        var steps: Int
        /// Échauffement : le chrono monte (depuis end - total)
        var up: Bool? = nil
    }
    var name: String
}

// Boutons de la Live Activity : exécutés dans l'app, même quand elle est en arrière-plan.

struct CoachPauseIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Mettre en pause ou reprendre le repos"
    init() {}
    func perform() async throws -> some IntentResult {
        #if !WIDGET
        await MainActor.run {
            CoachEngine.shared.restoreIfNeeded()
            CoachEngine.shared.togglePause()
        }
        #endif
        return .result()
    }
}

struct CoachPlusIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Ajouter 15 secondes de repos"
    init() {}
    func perform() async throws -> some IntentResult {
        #if !WIDGET
        await MainActor.run {
            CoachEngine.shared.restoreIfNeeded()
            CoachEngine.shared.addTime(15)
        }
        #endif
        return .result()
    }
}

struct CoachSkipIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Passer le repos"
    init() {}
    func perform() async throws -> some IntentResult {
        #if !WIDGET
        await MainActor.run {
            CoachEngine.shared.restoreIfNeeded()
            CoachEngine.shared.skipRest()
        }
        #endif
        return .result()
    }
}
