import SwiftUI

/// Avant de lancer le coach : chaque exercice de l'étape doit avoir une charge.
/// Sinon le téléphone vibre, les champs vides s'entourent de rouge et la page défile jusqu'au premier.
@MainActor func kgReady(store: Store, ui: UIState, day: Day, week: String, block: Int) -> Bool {
    let miss = store.missingKg(day: day, week: week, block: block)
    guard !miss.isEmpty else { return true }
    let ids = miss.map { day.id + "|" + week + "|" + $0 }
    ui.missingKg.formUnion(ids)
    ui.missingFocus = nil
    DispatchQueue.main.async { ui.missingFocus = ids.first }
    Haptics.missing()
    return false
}

/// Séance à lancer alors qu'une autre est encore ouverte
struct CoachStart: Equatable {
    var day: String, week: String, block: Int
    var openDay: String, openWeek: String
}

/// Lance le coach. Une seule séance à la fois : si une autre est ouverte, on demande d'abord quoi en faire.
@MainActor func launchCoach(store: Store, ui: UIState, day: Day, week: String, block: Int) {
    guard kgReady(store: store, ui: ui, day: day, week: week, block: block) else { return }
    let e = CoachEngine.shared
    let open: (String, String)? = e.active && !e.free ? (e.dayId, e.week) : store.openSession().map { ($0.day, $0.week) }
    if let open, open != (day.id, week) {
        ui.conflict = CoachStart(day: day.id, week: week, block: block, openDay: open.0, openWeek: open.1)
        return
    }
    if open == nil { Sante.shared.startLive() }
    e.start(day: day.id, week: week, block: block, at: store.reprendreEtape(day: day, week: week, block: block))
}

/// Réponse à « … est en cours » : l'enregistrer ou l'abandonner, puis lancer la nouvelle
@MainActor func resolveConflict(_ c: CoachStart, save: Bool, store: Store) {
    let e = CoachEngine.shared
    if e.active && e.dayId == c.openDay {
        if save { e.finishSession() } else { e.abandonSession(day: c.openDay, week: c.openWeek) }
    } else if save {
        store.finishSession(day: P.day(c.openDay), week: c.openWeek)
    } else {
        e.abandonSession(day: c.openDay, week: c.openWeek)
    }
    Sante.shared.startLive()
    e.start(day: c.day, week: c.week, block: c.block)
}
