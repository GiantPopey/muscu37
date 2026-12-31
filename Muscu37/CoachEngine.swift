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
    @ObservationIgnored var calibrating = false
    @ObservationIgnored var lastRep = 0
    @ObservationIgnored var needLead = true
    /// Série automatique au départ : durée prévue, et tempo déjà appris ou non
    @ObservationIgnored var prevue = (duree: 0.0, connu: false)
    /// La série part après un décompte (le côté a déjà été annoncé)
    @ObservationIgnored var leadFini = false

    @ObservationIgnored var timer: Timer?
    @ObservationIgnored var activity: Activity<CoachAttributes>?
    @ObservationIgnored var lastSecond = -1
    /// Vélo tranquille : dernier quart annoncé (4 = rien encore)
    @ObservationIgnored var quarter = 4
    @ObservationIgnored var pauseStart: Date?
    @ObservationIgnored var quietNotif = false
    /// Décompte sonore déjà programmé pour ce repos
    @ObservationIgnored var countdownArmed = false
    var store: Store { Store.shared }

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
    /// Repos après une série automatique : l'exercice dont « Plus lent » et « Plus vite » corrigent le tempo
    var tempoAuRepos: String? {
        guard !free, Tempo.auto, isRest, !inWarmup, at > 0 else { return nil }
        let s = steps[at - 1]
        return s.work && !s.warm && s.reps != nil ? s.ex : nil
    }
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
        if active { closeMark(done: false) } else {
            // Vélo oublié quand iOS avait fermé l'app : il s'arrête à sa fin prévue, avant que cette étape prenne sa place
            let avant = store.draft(day, week), ferme = store.fermerVelo(avant, day: P.day(day), week: week)
            if ferme.times != avant.times { store.setDraft(ferme, day, week) }
        }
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
    func advance(timed: Bool = true, seule: Bool = false) {
        if inWarmup { warmMarkFromChrono() }
        if timed { noteTempo(seule: seule) }
        // Pas entre gauche et droite : la voix annonce déjà le changement
        if timed, let s = step, s.work, !s.warm, s.cote != .gauche, !free { SoundKit.shared.serieFinie() }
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
    /// En-tête : « 1/8 séries » sans compter les repos ; « 2/6 minutes fortes » en vélo fractionné
    var compte: String? {
        guard !free, !inWarmup else { return nil }
        let total = Self.series(steps.filter { $0.work && !$0.warm }.map(\.ex))
        if total > 0 { return String(localized: "\(seriesFinies)/\(total) séries") }
        let fortes = steps.indices.filter { steps[$0].hard }
        return fortes.isEmpty ? nil : String(localized: "\(fortes.filter { $0 < at }.count)/\(fortes.count) minutes fortes")
    }

    // MARK: Interne

    func enter(keepEnd: Bool) {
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
                if Tempo.vierge && s.cote != .droite { calibWait = true } else { beginSeries(lead: needLead, change: s.cote == .droite) }
            }
            annonceCote(s)
            scheduleIdleNotif()
        } else {
            if s.hard && !keepEnd { Haptics.alert(sound: false) }
            restTotal = max(Double(s.secs), paused ?? 0, end.map { $0.timeIntervalSinceNow } ?? 0)
            if !keepEnd { end = Date().addingTimeInterval(Double(s.secs)); paused = nil; restTotal = Double(s.secs) }
            scheduleNotif()
            // Fin des deux côtés : la voix dit combien de temps on souffle
            if !keepEnd, at > 0, steps[at - 1].cote == .droite, s.secs <= 60 {
                // Après le carillon de fin de série
                let n = s.secs, ici = at
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { if self.at == ici, self.isRest { SoundKit.shared.say(String(localized: "Repos, \(n) secondes")) } }
            }
        }
        needLead = false
        lastSecond = -1
        quarter = 4
        resetCountdown()
        persist()
        updateActivity()
    }

    /// Répétitions restantes, dites au début de chacune : « 3, 2, dernière »
    func compte(_ reste: Int) -> String { reste == 1 ? L("dernière") : String(reste) }
}
