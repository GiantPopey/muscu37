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
/// Une autre étape commencée est quittée après une question, ses séries gardées (`accord` : la réponse est déjà donnée).
@MainActor func launchCoach(store: Store, ui: UIState, day: Day, week: String, block: Int, accord: Bool = false) {
    guard kgReady(store: store, ui: ui, day: day, week: week, block: block) else { return }
    let e = CoachEngine.shared
    let open: (String, String)? = e.active && !e.free ? (e.dayId, e.week) : store.openSession().map { ($0.day, $0.week) }
    if let open, open != (day.id, week) {
        ui.conflict = CoachStart(day: day.id, week: week, block: block, openDay: open.0, openWeek: open.1)
        return
    }
    if e.active, !e.free {
        // Même étape : on rouvre le coach
        if e.blockIndex == block { e.minimized = false; return }
        let faites = max(e.seriesFinies, e.minutesVelo), depuis = e.blockIndex
        if faites > 0 {
            guard accord else {
                ui.changement = ChangementEtape(depuis: depuis, faites: faites, vers: FeelTarget(day: day.id, week: week, block: block))
                return
            }
            e.quit()
            if store.draft(day.id, week).avant?.block == depuis { store.rendreEtape(day: day.id, week: week) }
            // Déjà notée à la main (résultat, ressenti) : on n'y touche pas
            let blocs = day.blocks(week)
            if depuis < blocs.count, case let b = blocs[depuis], !store.stepDone(b, fmt: P.fmt(b, upper: day.upper, week: week), store.draft(day.id, week)) { store.garderEtape(day: day.id, week: week, block: depuis) }
        }
    }
    if open == nil { Sante.shared.startLive() }
    // Une étape à moitié refaite (app fermée entre-temps) garde son ancien résultat si on en lance une autre
    if let x = store.draft(day.id, week).avant, x.block != block { store.rendreEtape(day: day.id, week: week) }
    // Étape déjà notée : on la refait, son ancien résultat attend que la nouvelle soit terminée
    store.refaireEtape(day: day, week: week, block: block)
    // Étape gardée en partie : ses résultats provisoires sont retirés, elle repart
    let place = store.reprise(day: day, week: week, block: block)
    e.start(day: day.id, week: week, block: block, at: place)
}

/// Réponse à « … est en cours » : l'enregistrer ou l'abandonner, puis lancer la nouvelle
@MainActor func resolveConflict(_ c: CoachStart, save: Bool, store: Store) {
    let e = CoachEngine.shared
    if e.active && e.dayId == c.openDay {
        if save { e.finishSession() } else { e.abandonSession(day: c.openDay, week: c.openWeek) }
    } else if save {
        // Coach fermé : personne d'autre n'écrit cette séance dans Santé
        if let l = store.finishSession(day: P.day(c.openDay), week: c.openWeek) { Sante.shared.ecrire(l, store) }
    } else {
        e.abandonSession(day: c.openDay, week: c.openWeek)
    }
    Sante.shared.startLive()
    e.start(day: c.day, week: c.week, block: c.block)
}
