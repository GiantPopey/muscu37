import Foundation
import ActivityKit
import Observation
import UIKit

/// Moteur du coach et du minuteur : indépendant de l'écran, pour que la Live Activity,
/// la Dynamic Island et ses boutons fonctionnent même app fermée.
@MainActor
@Observable
final class CoachEngine {
    static let shared = CoachEngine()

    var active = false
    var free = false
    var dayId = ""
    var week = "A"
    var blockIndex = 0
    var title = ""
    var steps: [Step] = []
    var at = 0
    var end: Date?
    /// Secondes restantes, figées pendant une pause
    var paused: Double?
    var restTotal: Double = 0
    /// Étape que le coach vient de terminer : l'écran demande alors le ressenti
    var finished: Int?

    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var activity: Activity<CoachAttributes>?
    @ObservationIgnored private var lastSecond = -1
    private var store: Store { Store.shared }

    var step: Step? { at < steps.count ? steps[at] : nil }
    var isRest: Bool { step.map { !$0.work } ?? false }
    var nextWork: Step? { steps.dropFirst(at + 1).first { $0.work } }
    var isPaused: Bool { paused != nil }

    func remaining(_ now: Date = Date()) -> Double {
        if let p = paused { return p }
        guard let e = end else { return 0 }
        return max(0, e.timeIntervalSince(now))
    }

    // MARK: Démarrage

    func start(day: String, week: String, block: Int, at: Int = 0, end: Date? = nil, paused: Double? = nil) {
        let d = P.day(day)
        let blocks = d.blocks(week)
        guard !blocks.isEmpty else { return }
        let i = min(max(block, 0), blocks.count - 1)
        let b = blocks[i]
        let f = P.fmt(b, upper: d.upper, week: week)
        let draft = store.draft(day, week)
        steps = P.steps(b, fmt: f).map { s in
            var s = s
            if s.work { s.ex = store.actual(s.ex, draft) }
            return s
        }
        title = b.ex.map { P.name(store.actual($0, draft)) }.joined(separator: " ↔ ")
        dayId = day
        self.week = week
        blockIndex = i
        free = false
        self.at = min(max(at, 0), steps.count)
        self.end = end
        self.paused = paused
        finished = nil
        active = true
        markStarted()
        adoptActivity()
        enter(keepEnd: end != nil || paused != nil)
        startTimer()
    }

    func startFree(seconds: Int) {
        steps = [Step(work: false, ex: "", label: "Minuteur", secs: seconds)]
        title = "Minuteur"
        free = true
        at = 0
        end = nil
        paused = nil
        finished = nil
        active = true
        adoptActivity()
        enter(keepEnd: false)
        startTimer()
    }

    /// Relance le coach depuis la sauvegarde (après un redémarrage de l'app, ou depuis un bouton de la Live Activity)
    func restoreIfNeeded() {
        guard !active, let c = store.data.coach, c.date == Store.today(), c.free == nil else { return }
        start(day: c.day, week: c.week, block: c.block, at: c.at, end: c.end, paused: c.paused)
    }

    // MARK: Actions

    func advance() {
        end = nil
        paused = nil
        at += 1
        enter(keepEnd: false)
    }

    func skipRest() { if isRest { advance() } }

    func togglePause() {
        guard isRest else { return }
        if let p = paused {
            end = Date().addingTimeInterval(p)
            paused = nil
        } else {
            paused = remaining()
            end = nil
        }
        Haptics.tap()
        scheduleNotif()
        persist()
        updateActivity()
    }

    func addTime(_ s: Double) {
        guard isRest else { return }
        if let p = paused { paused = p + s } else if let e = end { end = e.addingTimeInterval(s) }
        restTotal += s
        lastSecond = -1
        scheduleNotif()
        persist()
        updateActivity()
    }

    /// Ferme le coach. La séance reste en cours : ce qui est fait est gardé.
    func quit() {
        Notif.cancel("coach")
        stopTimer()
        endActivity()
        store.data.coach = nil
        store.save()
        active = false
    }

    // MARK: Interne

    private func enter(keepEnd: Bool) {
        Notif.cancel("coach")
        guard let s = step else {
            complete()
            return
        }
        if s.work {
            end = nil
            paused = nil
            restTotal = 0
        } else {
            restTotal = max(Double(s.secs), paused ?? 0, end.map { $0.timeIntervalSinceNow } ?? 0)
            if !keepEnd { end = Date().addingTimeInterval(Double(s.secs)); paused = nil; restTotal = Double(s.secs) }
            scheduleNotif()
        }
        lastSecond = -1
        persist()
        updateActivity()
    }

    private func scheduleNotif() {
        Notif.cancel("coach")
        guard paused == nil, let e = end else { return }
        let body = free ? "C'est reparti." : (nextWork.map { "\(P.name($0.ex)) · \($0.label)" } ?? "Fin de l'étape")
        Notif.schedule(id: "coach", at: e, title: "Repos terminé", body: body)
    }

    private func complete() {
        Notif.cancel("coach")
        stopTimer()
        endActivity()
        store.data.coach = nil
        store.save()
        if !free {
            finished = blockIndex
            Haptics.success()
        } else {
            Haptics.alert()
        }
        active = false
    }

    private func markStarted() {
        var d = store.draft(dayId, week)
        if d.started == nil {
            d.started = Date()
            store.setDraft(d, dayId, week)
        }
    }

    private func persist() {
        if free {
            store.data.coach = nil
        } else {
            store.data.coach = CoachSave(date: Store.today(), day: dayId, week: week, block: blockIndex, at: at,
                                         end: end, paused: paused, free: nil)
        }
        store.save()
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard active, isRest, paused == nil, let e = end else { return }
        let left = e.timeIntervalSinceNow
        let sec = Int(left.rounded(.up))
        if sec != lastSecond {
            lastSecond = sec
            if (1...3).contains(sec) && UIApplication.shared.applicationState == .active { SoundKit.shared.tick() }
        }
        if left <= 0 {
            // Revenu longtemps après la fin (app en arrière-plan) : la notification a déjà sonné
            if left > -3 && UIApplication.shared.applicationState == .active { Haptics.alert() }
            advance()
        }
    }

    // MARK: Live Activity

    private func state() -> CoachAttributes.ContentState {
        let rest = isRest
        let next = nextWork.map { "Ensuite : \(P.name($0.ex)) · \($0.label)" } ?? (free ? "" : "Fin de l'étape")
        return CoachAttributes.ContentState(
            rest: rest,
            title: rest ? (free ? "Minuteur" : "Repos") : P.name(step?.ex ?? ""),
            detail: rest ? next : (step?.label ?? ""),
            end: paused == nil ? end : nil,
            paused: paused,
            total: max(restTotal, 1),
            step: min(at + 1, steps.count),
            steps: steps.count)
    }

    private func adoptActivity() {
        if activity == nil { activity = Activity<CoachAttributes>.activities.first }
    }

    private func updateActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled, !Store.isUITest else { return }
        let content = ActivityContent(state: state(), staleDate: nil)
        if let a = activity {
            Task { await a.update(content) }
        } else {
            activity = try? Activity.request(attributes: CoachAttributes(name: title), content: content, pushType: nil)
        }
    }

    private func endActivity() {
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
