import Foundation
import ActivityKit
import Observation
import UIKit

struct EtapeArretee: Equatable { var block: Int, gardee: Bool }

/// Moteur du coach et du minuteur : indépendant de l'écran, pour que la Live Activity,
/// la Dynamic Island et ses boutons fonctionnent même app fermée.
@MainActor
@Observable
final class CoachEngine {
    static let shared = CoachEngine()

    var active = false
    /// Coach réduit en mini-barre : la séance continue
    var minimized = false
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
    /// Étape abandonnée depuis le coach : gardée en partie ou effacée (l'écran montre un bandeau)
    var arretee: EtapeArretee?
    /// Séance terminée depuis le coach : l'écran montre le résumé
    var ended: LogItem?
    /// « Tu es toujours là ? » affiché
    var stillThere = false
    /// Début de la série en cours (pour « toujours là ? »)
    var stepStart = Date()
    /// Les étapes incluent l'échauffement
    var withWarm = false
    /// Partie échauffée (« haut » ou « bas »)
    var warmRegion: String?
    /// Recalculés à chaque affichage : ils suivent la charge changée coach réduit
    var warmTips: [String] {
        let d = P.day(dayId), blocks = d.blocks(week)
        guard inWarmup, let region = warmRegion, blockIndex < blocks.count else { return [] }
        let b = blocks[blockIndex], f = P.fmt(b, upper: d.upper, week: week), draft = store.draft(dayId, week)
        let charges = b.ex.map { x -> (ex: String, kg: Double?) in
            let real = store.actual(x, draft)
            return (real, draft.kg[x + "|" + f] ?? store.startKg(real, f))
        }
        // Exercices de cette partie du corps dans la séance du jour : les conseils chauffent ces muscles-là
        let part = blocks.filter { P.region($0, dayUpper: d.upper) == region }.flatMap(\.ex).map { store.actual($0, draft) }
        return P.warmupTips(region: region, exercises: part, first: charges.first?.ex, kg: charges.first?.kg, force: b.kind == .heavy ? charges : [])
    }
    /// Séries automatiques (3/7) : série minutée en cours
    var autoWork = false
    /// Exercice jamais chronométré : la série d'étalonnage attend « Démarrer » ou « Passer », rien ne tourne
    var calibWait = false
    /// Décompte de 3 s avant la série (le temps de poser le téléphone)
    var leadIn: Date?
    /// Ce décompte est le changement de côté (gauche → droite)
    var changement = false
    /// Début réel de la série et temps de pause (tempo appris, animation calée sur le tempo)
    var seriesStart: Date?
    var seriesPaused: Double = 0
    @ObservationIgnored private var calibrating = false
    @ObservationIgnored private var lastRep = 0
    @ObservationIgnored private var needLead = true
    /// La série part après un décompte (le côté a déjà été annoncé)
    @ObservationIgnored private var leadFini = false

    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var activity: Activity<CoachAttributes>?
    @ObservationIgnored private var lastSecond = -1
    /// Vélo tranquille : dernier quart annoncé (4 = rien encore)
    @ObservationIgnored private var quarter = 4
    @ObservationIgnored private var pauseStart: Date?
    @ObservationIgnored private var quietNotif = false
    /// Décompte sonore déjà programmé pour ce repos
    @ObservationIgnored private var countdownArmed = false
    private var store: Store { Store.shared }

    var step: Step? { at < steps.count ? steps[at] : nil }
    var isRest: Bool { step.map { !$0.work } ?? false }
    var nextWork: Step? {
        // Cardio : le morceau suivant (minute facile, retour au calme…) ; rien après le dernier
        if let s = step, s.isSegment { return steps.dropFirst(at + 1).first }
        return steps.dropFirst(at + 1).first { $0.work }
    }
    var isPaused: Bool { paused != nil }
    /// La série en cours peut être automatique (étape 3/7, option activée)
    var autoStep: Bool { !free && Tempo.auto && step.map { $0.work && !$0.warm && $0.reps != nil } ?? false }
    /// Origine de l'animation calée sur le tempo (décalée des pauses)
    var animOrigin: Date? { autoWork ? seriesStart?.addingTimeInterval(seriesPaused) : nil }
    var animPeriod: Double? {
        guard autoWork, let n = step?.reps, n > 0 else { return nil }
        return restTotal / Double(n)
    }
    var inWarmup: Bool { step?.warm ?? false }
    /// Dernier minuteur du vélo : il finit sur le son de victoire
    var bikeEnd: Bool { !free && step?.isSegment == true && nextWork == nil }
    /// Minute forte du fractionné : le coach passe en framboise
    var hot: Bool { !free && step?.isSegment == true && step?.hard == true }

    func remaining(_ now: Date = Date()) -> Double {
        if let p = paused { return p }
        guard let e = end else { return 0 }
        return max(0, e.timeIntervalSince(now))
    }
    /// Temps à afficher : l'échauffement monte depuis 0:00, le reste descend
    func chrono(_ now: Date = Date()) -> Double { inWarmup ? (restTotal - remaining(now)).rounded(.down) : remaining(now) }

    // MARK: Démarrage

    func start(day: String, week: String, block: Int, at: Int = 0, end: Date? = nil, paused: Double? = nil, warm: Bool? = nil) {
        let d = P.day(day)
        let blocks = d.blocks(week)
        guard !blocks.isEmpty else { return }
        // Une autre étape était ouverte : son chrono s'arrête (un échauffement déjà fait compte)
        if active { closeMark(done: false) }
        let i = min(max(block, 0), blocks.count - 1)
        let b = blocks[i]
        let f = P.fmt(b, upper: d.upper, week: week)
        let draft = store.draft(day, week)
        var list = P.steps(b, fmt: f).map { s in
            var s = s
            if s.work || s.isSegment { s.ex = store.actual(s.ex, draft) }
            return s
        }
        // Échauffement libre une fois par partie du corps : au début du haut, puis au début du bas s'il y en a
        let region = P.region(b, dayUpper: d.upper)
        let blockStarted = draft.times.contains { $0.b == i && !$0.warm } || b.ex.contains { draft.res[$0 + "|" + f] != nil }
        let useWarm = region != nil && (warm ?? (Prefs.warmup && at == 0 && !store.echauffe(region!, day: d, week: week, draft) && !blockStarted))
        warmRegion = useWarm ? region : nil
        if useWarm, let region { list = P.warmup(region: region) + list }
        steps = list
        withWarm = useWarm
        title = b.ex.map { P.name(store.actual($0, draft)) }.joined(separator: " ↔ ")
        dayId = day
        self.week = week
        blockIndex = i
        free = false
        self.at = min(max(at, 0), steps.count)
        self.end = end
        self.paused = paused
        pauseStart = paused == nil ? nil : Date()
        finished = nil
        stillThere = false
        minimized = false
        active = true
        markStarted()
        closeMark(done: false)
        needLead = true
        adoptActivity()
        SoundKit.shared.startCoachSession()
        enter(keepEnd: end != nil || paused != nil)
        startTimer()
    }

    func startFree(seconds: Int) {
        steps = [Step(work: false, ex: "", label: String(localized: "Minuteur"), secs: seconds)]
        title = String(localized: "Minuteur")
        free = true
        withWarm = false
        at = 0
        end = nil
        paused = nil
        finished = nil
        stillThere = false
        minimized = false
        active = true
        adoptActivity()
        SoundKit.shared.startCoachSession()
        enter(keepEnd: false)
        startTimer()
    }

    /// Relance le coach depuis la sauvegarde (après un redémarrage de l'app, ou depuis un bouton de la Live Activity)
    func restoreIfNeeded() {
        guard !active, let c = store.data.coach, c.free == nil,
              c.date == Store.today() || store.draft(c.day, c.week).isOpen(),
              // Revenu après une longue absence : on propose d'abord le rattrapage
              store.catchUp() == nil else { return }
        start(day: c.day, week: c.week, block: c.block, at: c.at, end: c.end, paused: c.paused, warm: c.warm ?? false)
    }

    // MARK: Actions

    /// timed : false pour le bord droit et le glissement (la série est sautée : ni comptée, ni utile au tempo)
    func advance(timed: Bool = true) {
        if inWarmup { warmMarkFromChrono() }
        if timed { noteTempo() }
        if let p = pauseStart { addPaused(Date().timeIntervalSince(p)) }
        pauseStart = nil
        closeMark(done: timed)
        end = nil
        paused = nil
        at += 1
        enter(keepEnd: false)
    }

    func skipRest() { if isRest { advance() } }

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

    /// Série voisine (en sautant les repos) pour glisser d'une série à l'autre
    func neighbourWork(forward: Bool) -> Int? {
        let w = seriesIndices, c = currentSeries
        if forward { return isRest && w.contains(c) ? c : w.first { $0 > c } }
        return w.last { $0 < c }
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
        enter(keepEnd: false)
    }

    /// Décompte avant une série automatique : 3 s ; 8 s pour le robot de test (le simulateur de GitHub, lent,
    /// laissait parfois filer les 3 s avant de trouver le décompte à l'écran)
    static let decompte: TimeInterval = ProcessInfo.processInfo.arguments.contains("-uitest") ? 8 : 3
    /// Temps pour changer de côté entre la gauche et la droite (séries automatiques)
    static let changeCote: TimeInterval = ProcessInfo.processInfo.arguments.contains("-uitest") ? 8 : 2

    func togglePause() {
        guard isRest || autoWork else { return }
        if autoWork, paused != nil {
            // Reprise d'une série automatique : 3 s pour reprendre la position, puis la série repart
            leadIn = Date().addingTimeInterval(Self.decompte)
            Haptics.tap()
            persist()
            return
        }
        if let p = paused {
            end = Date().addingTimeInterval(p)
            paused = nil
            if let s = pauseStart { addPaused(Date().timeIntervalSince(s)) }
            pauseStart = nil
        } else {
            paused = remaining()
            end = nil
            pauseStart = Date()
        }
        Haptics.tap()
        lastSecond = -1
        resetCountdown()
        scheduleNotif()
        persist()
        updateActivity()
    }

    func addTime(_ s: Double) {
        guard isRest || autoWork, !inWarmup else { return }
        if let p = paused { paused = p + s } else if let e = end { end = e.addingTimeInterval(s) }
        restTotal += s
        lastSecond = -1
        resetCountdown()
        scheduleNotif()
        persist()
        updateActivity()
    }

    /// Réponse à « Tu es toujours là ? »
    func stillHere() {
        stillThere = false
        stepStart = Date()
        scheduleIdleNotif()
    }

    /// Ferme le coach. La séance reste en cours : ce qui est fait est gardé.
    /// auto : fermé sans toi après une longue absence ; ce n'est pas une action, l'absence continue de courir
    func quit(auto: Bool = false) {
        resetCountdown()
        if auto && !free {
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
        guard !free, let log = store.finishSession(day: day, week: wk) else { return }
        ended = log
    }

    private var marquesFinies: [TimeMark] { store.draft(dayId, week).times.filter { $0.b == blockIndex && $0.w && !$0.warm && $0.e != nil } }
    /// Séries finies de l'étape (celle en cours ne compte jamais)
    var seriesFinies: Int { Self.series(marquesFinies.map(\.x)) }
    /// Un côté à la fois : les deux côtés font une série
    static func series(_ exs: [String]) -> Int {
        Dictionary(grouping: exs, by: { $0 }).reduce(0) { $0 + $1.value.count / (P.unCote($1.key) ? 2 : 1) }
    }
    private var chauffe: Int { steps.prefix { $0.warm }.count }
    /// Places des séries finies (cases noires de la barre) : une série sautée reste claire
    var faites: Set<Int> { Set(marquesFinies.compactMap(\.i).map { $0 + chauffe }) }
    /// En-tête : « 1/8 séries » sans compter les repos ; « 2/6 minutes fortes » en vélo fractionné
    var compte: String? {
        guard !free, !inWarmup else { return nil }
        let total = Self.series(steps.filter { $0.work && !$0.warm }.map(\.ex))
        if total > 0 { return String(localized: "\(seriesFinies)/\(total) séries") }
        let fortes = steps.indices.filter { steps[$0].hard }
        return fortes.isEmpty ? nil : String(localized: "\(fortes.filter { $0 < at }.count)/\(fortes.count) minutes fortes")
    }
    /// Minutes de vélo pédalées dans l'étape (0 pour les autres exercices)
    var minutesVelo: Int {
        guard steps.contains(where: \.isSegment) else { return 0 }
        return Store.minutesVelo(store.draft(dayId, week).times, block: blockIndex, now: pauseStart ?? Date())
    }
    /// Minutes de vélo prévues
    var minutesPrevues: Int { steps.filter(\.isSegment).reduce(0) { $0 + $1.secs } / 60 }

    /// Abandonne l'étape seulement : ses séries finies sont gardées, ou elle est effacée. La séance continue dans les deux cas.
    /// Sans aucune série finie (ni minute de vélo), rien ne change : l'étape reste « À faire ».
    func abandonnerEtape(garder: Bool) {
        let i = blockIndex, finies = max(seriesFinies, minutesVelo)
        quit()
        guard !free, finies > 0 else { return }
        if garder { store.garderEtape(day: dayId, week: week, block: i) } else { store.effacerEtape(day: dayId, week: week, block: i) }
        arretee = EtapeArretee(block: i, gardee: garder)
    }

    /// Abandonne la séance : rien n'est enregistré, mais elle reste restaurable 24 h
    func abandonSession(day: String, week: String) {
        let c = store.data.coach.flatMap { $0.day == day && $0.week == week ? $0 : nil }
        if active && !free { quit() }
        store.abandonSession(day: day, week: week, coach: c)
    }

    // MARK: Interne

    private func enter(keepEnd: Bool) {
        Notif.cancel("coach")
        Notif.cancel("presence")
        closeMark()
        guard let s = step else {
            complete()
            return
        }
        if withWarm && !s.warm { markWarmDone() }
        openMark(s)
        stepStart = Date()
        stillThere = false
        autoWork = false; calibWait = false; leadIn = nil; calibrating = false; changement = false; leadFini = false
        seriesStart = nil; seriesPaused = 0; lastRep = 0
        if s.work {
            end = nil
            paused = nil
            pauseStart = nil
            restTotal = 0
            seriesStart = Date()
            if autoStep {
                // Le côté droit suit le gauche : jamais d'étalonnage entre les deux
                if !Tempo.connu(s.ex) && s.cote != .droite { calibWait = true } else { beginSeries(lead: needLead, change: s.cote == .droite) }
            }
            annonceCote(s)
            scheduleIdleNotif()
        } else {
            if s.hard && !keepEnd { Haptics.alert(sound: false) }
            restTotal = max(Double(s.secs), paused ?? 0, end.map { $0.timeIntervalSinceNow } ?? 0)
            if !keepEnd { end = Date().addingTimeInterval(Double(s.secs)); paused = nil; restTotal = Double(s.secs) }
            scheduleNotif()
            // Fin des deux côtés : la voix dit combien de temps on souffle
            if !keepEnd, at > 0, steps[at - 1].cote == .droite, s.secs <= 60 { SoundKit.shared.say(String(localized: "Repos, \(s.secs) secondes")) }
        }
        needLead = false
        lastSecond = -1
        quarter = 4
        resetCountdown()
        persist()
        updateActivity()
    }

    // MARK: Séries automatiques (3/7)

    private func beginSeries(lead: Bool, change: Bool = false) {
        changement = change && !lead
        if lead || change { leadIn = Date().addingTimeInterval(lead ? Self.decompte : Self.changeCote) } else { startAuto() }
    }

    /// Un côté à la fois : la voix dit par quel côté on commence, puis chaque changement.
    /// Série automatique qui part tout de suite : le côté est dit avec la première répétition (voir startAuto)
    private func annonceCote(_ s: Step) {
        guard let c = s.cote, !autoWork else { return }
        let m = P.membre(s.ex, c)
        let premiere = !steps[..<at].contains { $0.work && !$0.warm && $0.ex == s.ex }
        SoundKit.shared.say(premiere ? String(localized: "On commence par \(m)") : String(localized: "Maintenant, \(m)"))
    }

    /// Répétitions restantes, dites au début de chacune : « 3, 2, dernière »
    private func compte(_ reste: Int) -> String { reste == 1 ? L("dernière") : String(reste) }

    private func startAuto() {
        guard let s = step, s.work, let n = s.reps else { return }
        let d = Tempo.duree(s.ex, reps: n)
        restTotal = d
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
                if Tempo.connu(s.ex) { beginSeries(lead: true) } else { calibWait = true }
            }
        } else {
            autoWork = false; calibWait = false; leadIn = nil; calibrating = false
            end = nil; paused = nil
            persist()
        }
    }

    private func tickAuto(_ s: Step) {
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
            advance()
        }
    }

    /// Répétitions finies (affichage « Encore 2 »)
    func repsDone(_ now: Date = Date()) -> Int {
        guard autoWork, let n = step?.reps, n > 0, restTotal > 0 else { return 0 }
        return min(n, Int(max(0, restTotal - remaining(now)) / (restTotal / Double(n))))
    }

    /// Série 3/7 terminée (« Fait », fin automatique ou plus tôt) : un échantillon de tempo de plus
    private func noteTempo() {
        guard !free, let s = step, s.work, !s.warm, let n = s.reps, let st = seriesStart,
              leadIn == nil, !calibWait else { return }
        var pausedNow = seriesPaused
        if autoWork, paused != nil, let ps = pauseStart { pausedNow += Date().timeIntervalSince(ps) }
        Tempo.noter(s.ex, secondes: Date().timeIntervalSince(st) - pausedNow, reps: n)
    }

    /// La série commence vraiment maintenant (après le décompte) : son chrono repart de là
    private func restartMarkClock() {
        guard !free else { return }
        var d = store.draft(dayId, week)
        guard let i = d.times.lastIndex(where: { $0.e == nil && $0.w }) else { return }
        d.times[i].s = Date()
        store.setDraft(d, dayId, week)
    }

    /// Annule le décompte sonore programmé (pause, +15 s, série suivante, sortie)
    private func resetCountdown() {
        if countdownArmed { SoundKit.shared.cancelCountdown() }
        countdownArmed = false
        quietNotif = false
    }

    /// Notification de fin de repos : 5 s avant la fin, avec tout le décompte dans le son
    private func scheduleNotif() {
        Notif.cancel("coach")
        guard isRest, paused == nil, !inWarmup, let e = end else { return }
        let body = free ? String(localized: "C'est reparti.") : (nextWork.map { "\(P.name($0.ex)) · \($0.label)" } ?? String(localized: "Fin de l'étape"))
        let countdown = Prefs.countdown && e.timeIntervalSinceNow > 6
        Notif.schedule(id: "coach", at: countdown ? e.addingTimeInterval(-5) : e, title: String(localized: "Repos terminé"), body: body,
                       sound: SoundKit.notificationSound(countdown: countdown), urgent: true)
    }

    /// « Toujours là ? » en notification si l'app n'est pas au premier plan
    private func scheduleIdleNotif() {
        Notif.cancel("presence")
        guard !free, step?.work == true else { return }
        Notif.schedule(id: "presence", at: stepStart.addingTimeInterval(Double(Prefs.idleMinutes) * 60), title: L("Muscu 3/7"),
                       body: Relances.presence(seed: at + blockIndex * 31), sound: .default, urgent: true, category: "presence")
    }

    private func complete() {
        Notif.cancel("coach")
        Notif.cancel("presence")
        stopTimer()
        endActivity()
        SoundKit.shared.stopCoachSession()
        store.data.coach = nil
        store.save()
        if !free {
            finished = blockIndex
            Haptics.success()
        }
        minimized = false
        active = false
    }

    private func markStarted() {
        var d = store.draft(dayId, week)
        if d.started == nil {
            d.started = Date()
            store.setDraft(d, dayId, week)
        }
    }

    private func markWarmDone() {
        guard let r = warmRegion else { return }
        var d = store.draft(dayId, week)
        guard !d.warmed.contains(r) else { return }
        d.warmed.append(r)
        store.setDraft(d, dayId, week)
    }

    // MARK: Chronos des séries et des repos

    private func openMark(_ s: Step) {
        guard !free else { return }
        var d = store.draft(dayId, week)
        d.times.append(TimeMark(b: blockIndex, x: s.ex, l: s.label, w: s.work, warm: s.warm, s: Date(), e: nil, i: s.warm ? nil : at - chauffe))
        if d.times.count > 600 { d.times.removeFirst(d.times.count - 600) }
        store.setDraft(d, dayId, week)
    }

    /// Ferme le chrono en cours. Une série interrompue (coach fermé avant « Fait ») n'est pas comptée.
    private func closeMark(done: Bool = true) {
        guard !free, !dayId.isEmpty else { return }
        var d = store.draft(dayId, week)
        guard let i = d.times.lastIndex(where: { $0.e == nil }) else { return }
        let m = d.times[i]
        if !done && m.w { d.times.remove(at: i) } else {
            d.times[i].e = Date()
            // Série refaite : seule la dernière fois compte
            if m.w && !m.warm && m.i != nil { d.times.removeAll { $0.b == m.b && $0.i == m.i && $0.w && !$0.warm && $0.s != m.s } }
        }
        store.setDraft(d, dayId, week)
    }

    /// « Fait » à l'échauffement : le temps noté est celui du chrono (pauses exclues), en un seul morceau
    private func warmMarkFromChrono() {
        guard !free else { return }
        let spent = max(0, restTotal - remaining())
        var d = store.draft(dayId, week)
        d.times.removeAll { $0.warm && $0.b == blockIndex && $0.e != nil }
        guard let j = d.times.lastIndex(where: { $0.warm && $0.e == nil }) else { return }
        d.times[j].s = Date().addingTimeInterval(-spent)
        store.setDraft(d, dayId, week)
    }

    private func addPaused(_ secs: Double) {
        guard !free, secs > 0 else { return }
        var d = store.draft(dayId, week)
        d.pausedSecs += secs
        // Vélo : la pause ne compte pas dans les minutes pédalées
        if step?.isSegment == true, let i = d.times.lastIndex(where: { $0.e == nil }) { d.times[i].s += secs }
        store.setDraft(d, dayId, week)
    }

    private func persist() {
        if free {
            store.data.coach = nil
        } else {
            store.data.coach = CoachSave(date: Store.today(), day: dayId, week: week, block: blockIndex, at: at,
                                         end: end, paused: paused, free: nil, warm: withWarm)
        }
        store.save()
    }

    private func startTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        // Mode commun : le minuteur continue même pendant un défilement
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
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

    // MARK: Live Activity

    private func state() -> CoachAttributes.ContentState {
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
