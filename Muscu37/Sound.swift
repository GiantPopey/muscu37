import Foundation
import AVFoundation
import AudioToolbox
import UIKit
import UserNotifications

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
    private let q = DispatchQueue(label: "be.yen.muscu37.son", qos: .userInitiated)
    private var cache: [String: AVAudioPlayer] = [:]
    private var current: AVAudioPlayer?
    private var keepAlive: AVAudioPlayer?
    private var countdownPlayer: AVAudioPlayer?
    private var sessionOn = false
    private var ducked = false
    private let voice = AVSpeechSynthesizer()

    // MARK: Session audio (appelé sur q)

    private func activate(duck: Bool) {
        let s = AVAudioSession.sharedInstance()
        let opts: AVAudioSession.CategoryOptions = duck ? [.duckOthers] : [.mixWithOthers]
        if !sessionOn || duck != ducked {
            try? s.setCategory(.playback, mode: .default, options: opts)
            try? s.setActive(true)
            sessionOn = true
            ducked = duck
        }
    }

    private func relax() {
        // Fin du son : la musique reprend son volume, la session reste ouverte si le coach tourne
        guard sessionOn else { return }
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
            self.activate(duck: duck && Prefs.duck)
            guard let p = self.player(key, make) else { return }
            p.currentTime = 0
            self.current = p
            p.play()
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        guard player !== keepAlive else { return }
        q.asyncAfter(deadline: .now() + 0.25) {
            if self.current?.isPlaying != true && !self.voice.isSpeaking { self.relax() }
        }
    }

    // MARK: Coach ouvert : l'app reste active en arrière-plan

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
            if self.current?.isPlaying != true { self.relax() }
        }
    }

    // MARK: Sons

    /// Fin de repos : le son choisi, répété le nombre de fois choisi
    func end(force: Bool = false, choice: SoundChoice = Prefs.choice, repeats: Int = Prefs.repeats) {
        guard force || Prefs.sound else { return }
        if choice == .voix {
            q.async {
                self.activate(duck: Prefs.duck)
                let u = AVSpeechUtterance(string: Array(repeating: L("Go !"), count: repeats).joined(separator: " "))
                u.voice = AVSpeechSynthesisVoice(language: Locale.current.language.languageCode?.identifier == "fr" ? "fr-FR" : "en-US")
                self.voice.speak(u)
                self.q.asyncAfter(deadline: .now() + 2.5) { if !self.voice.isSpeaking { self.relax() } }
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
            if jouait, !self.voice.isSpeaking { self.relax() }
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

    /// Vélo tranquille : « Encore N minutes » (voix enregistrée en français et en anglais, voix de l'iPhone sinon) ; last : « Dernier effort ! » en plus
    /// Séries automatiques : la voix compte les répétitions
    func say(_ text: String) {
        guard Prefs.sound else { return }
        q.async {
            self.activate(duck: Prefs.duck)
            let u = AVSpeechUtterance(string: text)
            u.voice = AVSpeechSynthesisVoice(language: Locale.current.language.languageCode?.identifier == "fr" ? "fr-FR" : "en-US")
            u.rate = 0.55
            self.voice.stopSpeaking(at: .immediate)
            self.voice.speak(u)
            self.q.asyncAfter(deadline: .now() + 2) { if !self.voice.isSpeaking { self.relax() } }
        }
    }

    func announce(minutes m: Int, last: Bool) {
        guard Prefs.sound else { return }
        let name = "voix-" + (Locale.current.language.languageCode?.identifier == "fr" ? "" : "en-") + "\(m)" + (last ? "-fin" : "")
        if Bundle.main.url(forResource: name, withExtension: "mp3") != nil {
            play(name, duck: true) { Bundle.main.url(forResource: name, withExtension: "mp3").flatMap { try? Data(contentsOf: $0) } }
            return
        }
        q.async {
            self.activate(duck: Prefs.duck)
            let u = AVSpeechUtterance(string: String(localized: "Encore \(m) minutes.") + (last ? " " + L("Dernier effort !") : ""))
            self.voice.speak(u)
            self.q.asyncAfter(deadline: .now() + 4) { if !self.voice.isSpeaking { self.relax() } }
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

    // MARK: Fichiers WAV

    /// Plusieurs WAV (22 050 Hz, 16 bits, mono) posés à leur instant dans un seul enregistrement
    static func melange(_ sons: [(Double, String)]) -> Data? {
        var piste: [Int32] = [], entete: Data?
        for (quand, nom) in sons {
            guard let w = wav(nom), w.count > 44 else { return nil }
            if entete == nil { entete = Data(w.prefix(44)) }
            let d = [UInt8](w.dropFirst(44)), debut = Int(quand * 22050), n = d.count / 2
            if piste.count < debut + n { piste.append(contentsOf: [Int32](repeating: 0, count: debut + n - piste.count)) }
            for i in 0..<n { piste[debut + i] += Int32(Int16(bitPattern: UInt16(d[2 * i]) | UInt16(d[2 * i + 1]) << 8)) }
        }
        guard let entete else { return nil }
        var corps = Data(capacity: piste.count * 2)
        for v in piste {
            let u = UInt16(bitPattern: Int16(clamping: v))
            corps.append(UInt8(u & 0xFF)); corps.append(UInt8(u >> 8))
        }
        return withHeader(entete, corps)
    }

    static func wav(_ name: String) -> Data? {
        guard let u = Bundle.main.url(forResource: name, withExtension: "wav") else { return nil }
        return try? Data(contentsOf: u)
    }

    /// Répète un WAV PCM (en-tête de 44 octets) avec un court silence entre chaque son.
    static func repeated(_ name: String, _ n: Int) -> Data? {
        guard let w = wav(name) else { return nil }
        return repeatPCM(w, max(1, min(n, 5)))
    }

    static func repeatPCM(_ w: Data, _ n: Int, gap: Double = 0.15) -> Data? {
        guard w.count > 44, n >= 1 else { return nil }
        let pcm = w.dropFirst(44)
        var body = Data()
        for i in 0..<n {
            body.append(pcm)
            if i < n - 1 { body.append(Data(count: Int(22050 * gap) * 2)) }
        }
        return withHeader(w.prefix(44), body)
    }

    static func withHeader(_ h: Data, _ body: Data) -> Data {
        var out = Data(h)
        func put(_ v: UInt32, at o: Int) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { out.replaceSubrange(o..<(o + 4), with: $0) }
        }
        put(UInt32(36 + body.count), at: 4)
        put(UInt32(body.count), at: 40)
        out.append(body)
        return out
    }

    /// Décompte complet pour les notifications : 5 bips espacés d'une seconde, puis la sonnerie de fin
    static func countdownPCM(final: Data?) -> Data? {
        guard let t = wav("tic"), t.count > 44 else { return nil }
        let tic = t.dropFirst(44)
        let second = 22050 * 2
        var body = Data()
        for _ in 0..<5 {
            var s = Data(tic.prefix(second))
            if s.count < second { s.append(Data(count: second - s.count)) }
            body.append(s)
        }
        if let f = final, f.count > 44 { body.append(f.dropFirst(44)) }
        return withHeader(t.prefix(44), body)
    }

    /// Son des notifications de fin de repos, copié dans Library/Sounds
    static func notificationSound(countdown: Bool) -> UNNotificationSound? {
        guard Prefs.sound else { return nil }
        let c = Prefs.choice, n = Prefs.repeats
        let name = (countdown ? "decompte-" : "fin-") + "\(c.file)-\(n).wav"
        guard let lib = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first else { return .default }
        let dir = lib.appendingPathComponent("Sounds")
        let url = dir.appendingPathComponent(name)
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let final = repeated(c.file, n)
            let data = countdown ? countdownPCM(final: final) : final
            guard let d = data, (try? d.write(to: url)) != nil else { return .default }
        }
        return UNNotificationSound(named: UNNotificationSoundName(name))
    }
}

enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let net = UIImpactFeedbackGenerator(style: .medium)
    private static let doux = UIImpactFeedbackGenerator(style: .soft)
    private static let notif = UINotificationFeedbackGenerator()

    @MainActor private static var foreground: Bool { UIApplication.shared.applicationState == .active }

    /// Fin de repos : son de fin et vibration forte
    @MainActor static func alert(sound: Bool = true) {
        if Prefs.haptics {
            if foreground { notif.notificationOccurred(.success) } else { AudioServicesPlaySystemSound(kSystemSoundID_Vibrate) }
        }
        if sound { SoundKit.shared.end() }
    }
    /// Une seconde du décompte : bip court et vibration courte
    @MainActor static func countdown() {
        if Prefs.haptics {
            if foreground { rigid.impactOccurred(intensity: 0.9); rigid.prepare() } else { AudioServicesPlaySystemSound(kSystemSoundID_Vibrate) }
        }
    }
    /// « Tu es toujours là ? » : trois vibrations fortes, même si les vibrations du coach sont coupées
    @MainActor static func presence() {
        for i in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.45) {
                if foreground { notif.notificationOccurred(.warning) } else { AudioServicesPlaySystemSound(kSystemSoundID_Vibrate) }
            }
        }
    }
    /// Ligne glissée : un coup net quand elle passe le cran, un plus doux quand elle le repasse
    @MainActor static func cran(_ passe: Bool) {
        guard Prefs.haptics else { return }
        if passe { net.impactOccurred(intensity: 1); doux.prepare() } else { doux.impactOccurred(intensity: 0.7); net.prepare() }
    }
    @MainActor static func preparerCran() { if Prefs.haptics { net.prepare() } }
    @MainActor static func tap() {
        if Prefs.haptics { light.impactOccurred() }
    }
    /// Charge manquante : vibration d'erreur
    @MainActor static func missing() {
        if Prefs.haptics { notif.notificationOccurred(.error) }
    }
    @MainActor static func success() {
        if Prefs.haptics { notif.notificationOccurred(.success) }
    }
}
