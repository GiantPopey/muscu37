import Foundation
import AVFoundation

enum SoundChoice: String, CaseIterable, Identifiable {
    case long, bip, double, cloche, sifflet, gong, voix
    var id: String { rawValue }
    var label: String {
        switch self {
        case .long: return String(localized: "Long bip")
        case .bip: return String(localized: "Bip")
        case .double: return String(localized: "Double bip")
        case .cloche: return String(localized: "Cloche")
        case .sifflet: return String(localized: "Sifflet")
        case .gong: return String(localized: "Gong")
        case .voix: return String(localized: "Voix « Go »")
        }
    }
    /// Fichier joué (la voix n'existe pas en notification : long bip à la place)
    var file: String { self == .voix ? "long" : rawValue }
}

/// Réglages (UserDefaults), lus partout dans l'app.
enum Prefs {
    private static var d: UserDefaults { .standard }
    private static func bool(_ k: String, _ def: Bool) -> Bool { d.object(forKey: k) as? Bool ?? def }
    static var sound: Bool { bool("sound", true) }
    static var haptics: Bool { bool("haptics", true) }
    static var choice: SoundChoice { SoundChoice(rawValue: d.string(forKey: "sndChoice") ?? "") ?? .long }
    static var repeats: Int { min(max(d.object(forKey: "sndRepeats") as? Int ?? 1, 1), 5) }
    static var countdown: Bool { bool("sndCountdown", true) }
    static var duck: Bool { bool("sndDuck", true) }
    static var rewardSound: Bool { bool("rewSound", true) }
    static var rewardAnim: Bool { bool("rewAnim", true) }
    /// Échauffement en début de séance
    static var warmup: Bool { bool("warmup", true) }
    /// « Tu es toujours là ? » après N minutes sans action sur une série
    static var idleMinutes: Int { min(max(d.object(forKey: "idleMin") as? Int ?? 5, 2), 20) }
}

/// Sons du coach. Tout le travail audio se fait sur une file à part : l'animation du minuteur
/// n'est jamais bloquée, même quand la musique joue en même temps.
final class SoundKit: NSObject, AVAudioPlayerDelegate {
    static let shared = SoundKit()
    let q = DispatchQueue(label: "be.yen.muscu37.son", qos: .userInitiated)
    private var cache: [String: AVAudioPlayer] = [:]
    var current: AVAudioPlayer?
    private var keepAlive: AVAudioPlayer?
    private var countdownPlayer: AVAudioPlayer?
    private var sessionOn = false
    private var ducked = false
    /// Voix de l'iPhone : « Go ! », et secours quand un enregistrement manque
    let voice = AVSpeechSynthesizer()
    // Canal de la voix du coach (VoixCoach.swift) : un enregistrement en cours, ceux qui suivent, et le tour qui a parlé en dernier
    var parle: AVAudioPlayer?
    var suite: [URL] = []
    var tour = 0
    /// Ce que la voix vient de dire (tests)
    var ecoute: (([String]) -> Void)?

    override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(interruption), name: AVAudioSession.interruptionNotification, object: nil)
    }

    /// Appel, réveil : iOS coupe tout. La phrase est oubliée ; le coach retrouve sa session à la fin
    @objc private func interruption(_ n: Notification) {
        let fini = (n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.ended.rawValue
        q.async {
            self.couperVoix()
            self.sessionOn = false
            self.ducked = false
            if fini, self.keepAlive != nil { self.activate(duck: false); self.keepAlive?.play() }
        }
    }

    // MARK: Session audio (appelé sur q)

    func activate(duck: Bool) {
        let s = AVAudioSession.sharedInstance()
        let opts: AVAudioSession.CategoryOptions = duck ? [.duckOthers] : [.mixWithOthers]
        if !sessionOn || duck != ducked {
            try? s.setCategory(.playback, mode: .default, options: opts)
            try? s.setActive(true)
            sessionOn = true
            ducked = duck
        }
    }

    func relax() {
        // Fin du son : la musique reprend son volume, la session reste ouverte si le coach tourne. Rien tant qu'un son ou la voix joue
        guard sessionOn, current?.isPlaying != true, parle == nil, suite.isEmpty, !voice.isSpeaking else { return }
        if keepAlive?.isPlaying == true {
            if ducked { activate(duck: false) }
        } else {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            sessionOn = false
            ducked = false
        }
    }

    private func player(_ key: String, _ make: () -> Data?) -> AVAudioPlayer? {
        if let p = cache[key] { return p }
        guard let d = make(), let p = try? AVAudioPlayer(data: d) else { return nil }
        p.delegate = self
        p.prepareToPlay()
        cache[key] = p
        return p
    }

    private func play(_ key: String, duck: Bool, _ make: @escaping () -> Data?) {
        q.async {
            self.couperVoix()
            self.activate(duck: duck && Prefs.duck)
            guard let p = self.player(key, make) else { return }
            p.currentTime = 0
            self.current = p
            p.play()
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        guard player !== keepAlive else { return }
        q.async { if player === self.parle { self.parle = nil; self.continuer() } }
        q.asyncAfter(deadline: .now() + 0.25) { self.relax() }
    }

    // MARK: Coach ouvert : l'app reste active en arrière-plan

    /// Retour dans l'app : iOS ne dit pas toujours qu'un appel est fini, la piste silencieuse repart
    func reveiller() {
        q.async { if let k = self.keepAlive, !k.isPlaying { self.activate(duck: false); k.play() } }
    }

    /// Démarre une piste silencieuse : iOS garde l'app active pour jouer le décompte écran verrouillé.
    func startCoachSession() {
        q.async {
            self.activate(duck: false)
            if self.keepAlive == nil, let d = SoundKit.wav("silence"), let p = try? AVAudioPlayer(data: d) {
                p.numberOfLoops = -1
                p.volume = 0.01
                self.keepAlive = p
            }
            self.keepAlive?.play()
            // Préchargement : aucun décodage pendant le décompte
            _ = self.player("tic", { SoundKit.repeated("tic", 1) })
            _ = self.player("serie", { SoundKit.repeated("serie", 1) })
            let c = Prefs.choice, n = Prefs.repeats
            _ = self.player("fin-\(c.file)-\(n)", { SoundKit.repeated(c.file, n) })
        }
    }

    func stopCoachSession() {
        q.async {
            self.keepAlive?.stop()
            self.keepAlive = nil
            self.relax()
        }
    }

    // MARK: Sons

    /// Fin de repos : le son choisi, répété le nombre de fois choisi
    func end(force: Bool = false, choice: SoundChoice = Prefs.choice, repeats: Int = Prefs.repeats) {
        guard force || Prefs.sound else { return }
        if choice == .voix {
            q.async {
                self.couperVoix()
                self.activate(duck: Prefs.duck)
                let u = AVSpeechUtterance(string: Array(repeating: L("Go !"), count: repeats).joined(separator: " "))
                u.voice = AVSpeechSynthesisVoice(language: Locale.current.language.languageCode?.identifier == "fr" ? "fr-FR" : "en-US")
                self.voice.speak(u)
                self.q.asyncAfter(deadline: .now() + 2.5) { self.relax() }
            }
            return
        }
        play("fin-\(choice.file)-\(repeats)", duck: true) { SoundKit.repeated(choice.file, repeats) }
    }

    /// Décompte des 5 dernières secondes joué d'un seul tenant : 5 bips à exactement 1 s d'écart, puis le son de fin.
    /// (Des bips lancés un par un partaient chacun avec un retard différent : le rythme semblait s'accélérer.)
    /// victory : fin du vélo, le jackpot remplace le son de fin (dans le même enregistrement : jamais de chevauchement)
    func countdown(endingAt end: Date, victory: Bool = false) {
        guard Prefs.sound, Prefs.countdown else { return }
        let c = Prefs.choice, n = Prefs.repeats
        q.async {
            self.countdownPlayer?.stop()
            self.couperVoix()
            self.activate(duck: Prefs.duck)
            let key = victory ? "decompte-jackpot" : "decompte-\(c.file)-\(n)"
            let final = victory ? SoundKit.repeated("jackpot", 1) : (c == .voix ? nil : SoundKit.repeated(c.file, n))
            guard let p = self.player(key, { SoundKit.countdownPCM(final: final) }) else { return }
            let delay = end.timeIntervalSinceNow - 5
            if delay <= 0 {
                p.currentTime = min(-delay, max(p.duration - 0.05, 0))
                p.play()
            } else {
                p.currentTime = 0
                p.play(atTime: p.deviceCurrentTime + delay)
            }
            self.current = p
            self.countdownPlayer = p
        }
    }

    func cancelCountdown() {
        q.async {
            guard let p = self.countdownPlayer else { return }
            let jouait = p.isPlaying
            p.stop()
            self.countdownPlayer = nil
            // Un son arrêté ne signale pas sa fin : la musique reprend son volume ici
            if jouait { self.relax() }
        }
    }

    /// Petit bip seul (aperçu dans les réglages)
    func tick() {
        guard Prefs.sound, Prefs.countdown else { return }
        play("tic", duck: true) { SoundKit.repeated("tic", 1) }
    }

    /// Série finie : carillon court, différent du son de fin de repos
    func serieFinie() {
        guard Prefs.sound else { return }
        play("serie", duck: true) { SoundKit.repeated("serie", 1) }
    }

    /// Jingle de récompense (désactivable à part)
    func reward(levelUp: Bool = false, rank: Bool = false, force: Bool = false) {
        guard force || Prefs.rewardSound else { return }
        let n = rank ? "rang" : (levelUp ? "niveau" : "recompense")
        play(n, duck: false) { SoundKit.repeated(n, 1) }
    }

    /// Vélo tranquille : « Encore N minutes » (voix enregistrée, la même quelle que soit la voix du coach ; muette sans voix) ; last : « Dernier effort ! » en plus
    func announce(minutes m: Int, last: Bool) {
        guard Prefs.sound, Voix.choisie != .aucune else { return }
        let name = "voix-" + (Locale.current.language.languageCode?.identifier == "fr" ? "" : "en-") + "\(m)" + (last ? "-fin" : "")
        if Bundle.main.url(forResource: name, withExtension: "mp3") != nil {
            play(name, duck: true) { Bundle.main.url(forResource: name, withExtension: "mp3").flatMap { try? Data(contentsOf: $0) } }
            return
        }
        q.async {
            self.activate(duck: Prefs.duck)
            let u = AVSpeechUtterance(string: String(localized: "Encore \(m) minutes.") + (last ? " " + L("Dernier effort !") : ""))
            self.voice.speak(u)
            self.q.asyncAfter(deadline: .now() + 4) { self.relax() }
        }
    }

    /// Son de réussite façon casino (bandeau d'exercice ou d'étape) ; suit le réglage « Son des récompenses »
    func jackpot(force: Bool = false) {
        guard force || Prefs.rewardSound else { return }
        play("jackpot", duck: false) { SoundKit.repeated("jackpot", 1) }
    }

    /// Fin de séance : un seul enregistrement, calé sur l'animation (jetons de chaque ligne d'XP, total, puis la barre)
    func finDeSeance(lignes n: Int, paquet: Double, barre: Bool) {
        guard Prefs.rewardSound, n > 0 else { return }
        let sons = (0..<n).map { (0.5 + Double($0) * paquet, "xp-\(min($0 + 1, 4))") } + [(0.5 + Double(n) * paquet, barre ? "fin-barre" : "fin-total")]
        let depart = Date()
        q.async {
            self.couperVoix()
            self.activate(duck: false)
            guard let p = self.player("fin-seance-\(n)-\(barre)", { SoundKit.melange(sons) }) else { return }
            // Le temps de préparer le son est rattrapé : il reste calé sur l'animation
            p.currentTime = min(Date().timeIntervalSince(depart), p.duration)
            self.current = p
            p.play()
        }
    }
    /// Écran quitté avant la fin : le son s'arrête avec lui
    func finCoupee() {
        q.async { for (k, p) in self.cache where k.hasPrefix("fin-seance-") && p.isPlaying { p.stop() } }
    }
}
