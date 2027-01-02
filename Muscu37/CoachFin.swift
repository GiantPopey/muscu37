import Foundation
import ActivityKit
import Observation
import UIKit

/// Fin d'une étape ou de la séance, et compte de ce qui est fait
extension CoachEngine {
    /// Ferme le coach. La séance reste en cours : ce qui est fait est gardé.
    /// auto : fermé sans toi après une longue absence ; ce n'est pas une action, l'absence continue de courir
    func quit(auto: Bool = false) {
        resetCountdown()
        if auto {
            store.fermerSansAction(day: dayId, week: week, pause: pauseStart)
        } else {
            if let p = pauseStart { addPaused(Date().timeIntervalSince(p)) }
            closeMark(done: false)
        }
        pauseStart = nil
        Notif.cancel("coach")
        Notif.cancel("presence")
        stopTimer()
        endActivity()
        SoundKit.shared.taire()
        SoundKit.shared.stopCoachSession()
        store.data.coach = nil
        store.save()
        stillThere = false
        minimized = false
        active = false
    }

    /// Termine la séance depuis le coach : ce qui est fait est enregistré
    func finishSession() {
        let day = P.day(dayId), wk = week
        quit()
        guard let log = store.finishSession(day: day, week: wk) else { return }
        ended = log
    }

    var marquesFinies: [TimeMark] { store.draft(dayId, week).times.filter { $0.b == blockIndex && $0.w && !$0.warm && $0.e != nil } }
    /// Séries finies de l'étape (celle en cours ne compte jamais)
    var seriesFinies: Int { Self.series(marquesFinies.map(\.x)) }
    /// Un côté à la fois : les deux côtés font une série
    nonisolated static func series(_ exs: [String]) -> Int {
        Dictionary(grouping: exs, by: { $0 }).reduce(0) { $0 + $1.value.count / (P.unCote($1.key) ? 2 : 1) }
    }
    var chauffe: Int { steps.prefix { $0.warm }.count }
    /// Places des séries finies (cases noires de la barre) : une série sautée reste claire
    var faites: Set<Int> { Set(marquesFinies.compactMap(\.i).map { $0 + chauffe }) }
    /// Minutes de vélo pédalées dans l'étape (0 pour les autres exercices)
    var minutesVelo: Int {
        guard steps.contains(where: \.isSegment) else { return 0 }
        return Store.minutesVelo(store.draft(dayId, week).times, block: blockIndex, now: pauseStart ?? Date())
    }
    /// Minutes de vélo prévues
    var minutesPrevues: Int { steps.filter(\.isSegment).reduce(0) { $0 + $1.secs } / 60 }

    /// L'étape du coach a déjà un résultat, mis de côté
    var refaite: Bool { store.draft(dayId, week).avant?.block == blockIndex }

    /// Abandonne l'étape seulement : ses séries finies sont gardées, ou elle est effacée. La séance continue dans les deux cas.
    /// Sans aucune série finie (ni minute de vélo), rien ne change : l'étape reste « À faire ».
    func abandonnerEtape(garder: Bool) {
        let i = blockIndex, finies = max(seriesFinies, minutesVelo), refaite = self.refaite
        quit()
        // Étape refaite puis abandonnée : l'ancien résultat revient, les séries refaites sont oubliées
        if refaite {
            store.rendreEtape(day: dayId, week: week)
            arretee = EtapeArretee(block: i, gardee: true)
            return
        }
        guard finies > 0 else { return }
        if garder { store.garderEtape(day: dayId, week: week, block: i) } else { store.effacerEtape(day: dayId, week: week, block: i) }
        arretee = EtapeArretee(block: i, gardee: garder)
    }

    /// Abandonne la séance : rien n'est enregistré, mais elle reste restaurable 24 h
    func abandonSession(day: String, week: String) {
        let c = store.data.coach.flatMap { $0.day == day && $0.week == week ? $0 : nil }
        if active { quit() }
        store.abandonSession(day: day, week: week, coach: c)
    }

    func complete() {
        Notif.cancel("coach")
        Notif.cancel("presence")
        stopTimer()
        endActivity()
        // Dite d'abord : la session audio reste ouverte jusqu'au bout de la phrase
        phraseFin()
        SoundKit.shared.stopCoachSession()
        store.data.coach = nil
        store.save()
        finished = blockIndex
        Haptics.success()
        minimized = false
        active = false
    }
}
