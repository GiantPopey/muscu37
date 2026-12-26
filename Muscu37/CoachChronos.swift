import Foundation
import Observation
import UIKit

/// Chronos des séries et des repos, minuteur et notifications
extension CoachEngine {
    /// La série commence vraiment maintenant (après le décompte) : son chrono repart de là
    func restartMarkClock() {
        guard !free else { return }
        var d = store.draft(dayId, week)
        guard let i = d.times.lastIndex(where: { $0.e == nil && $0.w }) else { return }
        d.times[i].s = Date()
        store.setDraft(d, dayId, week)
    }

    /// Annule le décompte sonore programmé (pause, +15 s, série suivante, sortie)
    func resetCountdown() {
        if countdownArmed { SoundKit.shared.cancelCountdown() }
        countdownArmed = false
        quietNotif = false
    }

    /// Notification de fin de repos : 5 s avant la fin, avec tout le décompte dans le son
    func scheduleNotif() {
        Notif.cancel("coach")
        guard isRest, paused == nil, !inWarmup, let e = end else { return }
        let body = free ? String(localized: "C'est reparti.") : (nextWork.map { "\(P.name($0.ex)) · \($0.label)" } ?? String(localized: "Fin de l'étape"))
        let countdown = Prefs.countdown && e.timeIntervalSinceNow > 6
        Notif.schedule(id: "coach", at: countdown ? e.addingTimeInterval(-5) : e, title: String(localized: "Repos terminé"), body: body,
                       sound: SoundKit.notificationSound(countdown: countdown), urgent: true)
    }

    /// « Toujours là ? » en notification si l'app n'est pas au premier plan
    func scheduleIdleNotif() {
        Notif.cancel("presence")
        guard !free, step?.work == true else { return }
        Notif.schedule(id: "presence", at: stepStart.addingTimeInterval(Double(Prefs.idleMinutes) * 60), title: L("Muscu 3/7"),
                       body: Relances.presence(seed: at + blockIndex * 31), sound: .default, urgent: true, category: "presence")
    }

    func markStarted() {
        var d = store.draft(dayId, week)
        if d.started == nil {
            d.started = Date()
            store.setDraft(d, dayId, week)
        }
    }

    func markWarmDone() {
        guard let r = warmRegion else { return }
        var d = store.draft(dayId, week)
        guard !d.warmed.contains(r) else { return }
        d.warmed.append(r)
        store.setDraft(d, dayId, week)
    }

    // MARK: Chronos des séries et des repos

    func openMark(_ s: Step) {
        guard !free else { return }
        var d = store.draft(dayId, week)
        d.times.append(TimeMark(b: blockIndex, x: s.ex, l: s.label, w: s.work, warm: s.warm, s: Date(), e: nil, i: s.warm ? nil : at - chauffe))
        if d.times.count > 600 { d.times.removeFirst(d.times.count - 600) }
        store.setDraft(d, dayId, week)
    }

    /// Ferme le chrono en cours. Une série interrompue (coach fermé avant « Fait ») n'est pas comptée.
    func closeMark(done: Bool = true) {
        guard !free, !dayId.isEmpty else { return }
        var d = store.draft(dayId, week)
        guard let i = d.times.lastIndex(where: { $0.e == nil }) else { return }
        let m = d.times[i]
        if !done && m.w { d.times.remove(at: i) } else {
            // Vélo : fini à la fin du minuteur, même si l'app n'a été rouverte que plus tard
            let velo = step?.isSegment == true && paused == nil ? end : nil
            d.times[i].e = max(m.s, min(velo ?? Date(), Date()))
            // Série refaite : seule la dernière fois compte
            if m.w && !m.warm && m.i != nil { d.times.removeAll { $0.b == m.b && $0.i == m.i && $0.w && !$0.warm && $0.s != m.s } }
        }
        store.setDraft(d, dayId, week)
    }

    /// « Fait » à l'échauffement : le temps noté est celui du chrono (pauses exclues), en un seul morceau
    func warmMarkFromChrono() {
        guard !free else { return }
        let spent = max(0, restTotal - remaining())
        var d = store.draft(dayId, week)
        d.times.removeAll { $0.warm && $0.b == blockIndex && $0.e != nil }
        guard let j = d.times.lastIndex(where: { $0.warm && $0.e == nil }) else { return }
        d.times[j].s = Date().addingTimeInterval(-spent)
        store.setDraft(d, dayId, week)
    }

    func addPaused(_ secs: Double) {
        guard !free, secs > 0 else { return }
        var d = store.draft(dayId, week)
        d.pausedSecs += secs
        // Vélo : la pause ne compte pas dans les minutes pédalées
        if step?.isSegment == true, let i = d.times.lastIndex(where: { $0.e == nil }) { d.times[i].s += secs }
        store.setDraft(d, dayId, week)
    }

    func persist() {
        if free {
            store.data.coach = nil
        } else {
            store.data.coach = CoachSave(date: Store.today(), day: dayId, week: week, block: blockIndex, at: at,
                                         end: end, paused: paused, free: nil, warm: withWarm)
        }
        store.save()
    }

    func startTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        // Mode commun : le minuteur continue même pendant un défilement
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    func tick() {
        guard active else { return }
        // Série sans action depuis longtemps : « Tu es toujours là ? », puis pause automatique après 20 min
        if let s = step, s.work, !free, autoWork || leadIn != nil {
            tickAuto(s)
            return
        }
        if let s = step, s.work, !free {
            let idle = Date().timeIntervalSince(stepStart)
            // « Tu es toujours là ? » : notification (bannière même app ouverte) + vibrations insistantes
            if !stillThere && idle > Double(Prefs.idleMinutes) * 60 {
                stillThere = true
                Haptics.presence()
            }
            if stillThere && idle > Double(Prefs.idleMinutes) * 60 + 20 * 60 { quit(auto: true) }
            return
        }
        guard isRest, paused == nil, let e = end else { return }
        let left = e.timeIntervalSinceNow
        // Échauffement : chrono libre qui monte, sans signal ni décompte
        if inWarmup {
            if left <= 0 { advance() }
            return
        }
        let sec = Int(left.rounded(.up))
        // Vélo tranquille (un seul minuteur) : la voix annonce chaque quart du temps, « encore 15 minutes »…
        if let s = step, s.isSegment, steps.count == 1, left > 0 {
            let q = Int((left / max(restTotal / 4, 1)).rounded(.up))
            if q < quarter {
                quarter = q
                if (1...3).contains(q) { SoundKit.shared.announce(minutes: Int((restTotal / 4 * Double(q) / 60).rounded()), last: q == 1) }
            }
        }
        // L'app tourne encore en arrière-plan : elle joue le décompte elle-même, la notification devient muette
        if !quietNotif && left <= 6.5 && left > 0 {
            quietNotif = true
            let body = free ? String(localized: "C'est reparti.") : (nextWork.map { "\(P.name($0.ex)) · \($0.label)" } ?? String(localized: "Fin de l'étape"))
            Notif.cancel("coach")
            Notif.schedule(id: "coach", at: e, title: String(localized: "Repos terminé"), body: body, sound: nil, urgent: true)
        }
        // Un seul son pour tout le décompte, programmé à l'échantillon près
        if !countdownArmed && Prefs.countdown && left <= 6.2 && left > 0.4 {
            countdownArmed = true
            SoundKit.shared.countdown(endingAt: e, victory: bikeEnd)
        }
        if sec != lastSecond {
            lastSecond = sec
            if (1...5).contains(sec) && Prefs.countdown { Haptics.countdown() }
        }
        if left <= 0 {
            // Revenu longtemps après la fin : la notification a déjà sonné.
            // Le son de fin fait partie du décompte, sauf pour la voix.
            let bike = bikeEnd, played = countdownArmed && (bike || Prefs.choice != .voix)
            countdownArmed = false
            if left > -3 {
                Haptics.alert(sound: !played && !bike)
                // Fin du vélo sans décompte : le jackpot à la place du son de fin
                if bike && !played && Prefs.sound { SoundKit.shared.jackpot(force: true) }
            }
            advance()
        }
    }
}
