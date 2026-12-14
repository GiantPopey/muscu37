import Foundation
import AVFoundation
import UIKit
import UserNotifications

enum SoundChoice: String, CaseIterable, Identifiable {
    case bip, double, cloche, sifflet, gong, voix
    var id: String { rawValue }
    var label: String {
        switch self {
        case .bip: return "Bip"
        case .double: return "Double bip"
        case .cloche: return "Cloche"
        case .sifflet: return "Sifflet"
        case .gong: return "Gong"
        case .voix: return "Voix « Go »"
        }
    }
    /// Fichier joué (la voix n'existe pas en notification : double bip à la place)
    var file: String { self == .voix ? "double" : rawValue }
}

/// Réglages (UserDefaults), lus partout dans l'app.
enum Prefs {
    private static var d: UserDefaults { .standard }
    private static func bool(_ k: String, _ def: Bool) -> Bool { d.object(forKey: k) as? Bool ?? def }
    static var sound: Bool { bool("sound", true) }
    static var haptics: Bool { bool("haptics", true) }
    static var choice: SoundChoice { SoundChoice(rawValue: d.string(forKey: "sndChoice") ?? "") ?? .double }
    static var repeats: Int { min(max(d.object(forKey: "sndRepeats") as? Int ?? 2, 1), 5) }
    static var countdown: Bool { bool("sndCountdown", true) }
    static var duck: Bool { bool("sndDuck", true) }
    static var rewardSound: Bool { bool("rewSound", true) }
    static var rewardAnim: Bool { bool("rewAnim", true) }
}

final class SoundKit: NSObject, AVAudioPlayerDelegate {
    static let shared = SoundKit()
    private var player: AVAudioPlayer?
    private let voice = AVSpeechSynthesizer()

    private func activate() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .default, options: Prefs.duck ? [.duckOthers] : [.mixWithOthers])
        try? s.setActive(true)
    }

    private func deactivateSoon(_ delay: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard self?.player?.isPlaying != true, self?.voice.isSpeaking != true else { return }
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func play(_ data: Data?) {
        guard let data else { return }
        activate()
        player = try? AVAudioPlayer(data: data)
        player?.delegate = self
        player?.play()
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) { deactivateSoon(0.15) }

    /// Fin de repos : le son choisi, répété le nombre de fois choisi
    func end(force: Bool = false, choice: SoundChoice = Prefs.choice, repeats: Int = Prefs.repeats) {
        guard force || Prefs.sound else { return }
        if choice == .voix {
            activate()
            let u = AVSpeechUtterance(string: Array(repeating: "Go !", count: repeats).joined(separator: " "))
            u.voice = AVSpeechSynthesisVoice(language: "fr-FR")
            voice.speak(u)
            deactivateSoon(2.5)
            return
        }
        play(SoundKit.repeated(choice.file, repeats))
    }

    /// Petit bip du décompte 3-2-1
    func tick() {
        guard Prefs.sound, Prefs.countdown else { return }
        play(SoundKit.repeated("tic", 1))
    }

    /// Jingle de récompense (désactivable à part)
    func reward(levelUp: Bool = false, force: Bool = false) {
        guard force || Prefs.rewardSound else { return }
        play(SoundKit.repeated(levelUp ? "niveau" : "recompense", 1))
    }

    // MARK: Fichiers WAV

    static func wav(_ name: String) -> Data? {
        guard let u = Bundle.main.url(forResource: name, withExtension: "wav") else { return nil }
        return try? Data(contentsOf: u)
    }

    /// Répète un WAV PCM (en-tête de 44 octets) avec un court silence entre chaque son.
    static func repeated(_ name: String, _ n: Int) -> Data? {
        guard let w = wav(name) else { return nil }
        return repeatPCM(w, max(1, min(n, 5)))
    }

    static func repeatPCM(_ w: Data, _ n: Int) -> Data? {
        guard w.count > 44, n >= 1 else { return nil }
        let header = w.prefix(44)
        let pcm = w.dropFirst(44)
        let gap = Data(count: 22050 * 2 * 15 / 100)   // 0,15 s de silence (22,05 kHz, 16 bits mono)
        var body = Data()
        for i in 0..<n {
            body.append(pcm)
            if i < n - 1 { body.append(gap) }
        }
        var out = Data(header)
        func put(_ v: UInt32, at o: Int) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { out.replaceSubrange(o..<(o + 4), with: $0) }
        }
        put(UInt32(36 + body.count), at: 4)
        put(UInt32(body.count), at: 40)
        out.append(body)
        return out
    }

    /// Son des notifications de fin de repos : copie répétée dans Library/Sounds
    static func notificationSound() -> UNNotificationSound? {
        guard Prefs.sound else { return nil }
        let c = Prefs.choice, n = Prefs.repeats
        let name = "fin-\(c.file)-\(n).wav"
        guard let lib = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first else { return .default }
        let dir = lib.appendingPathComponent("Sounds")
        let url = dir.appendingPathComponent(name)
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            guard let d = repeated(c.file, n), (try? d.write(to: url)) != nil else { return .default }
        }
        return UNNotificationSound(named: UNNotificationSoundName(name))
    }
}

enum Haptics {
    static func alert() {
        if Prefs.haptics { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        SoundKit.shared.end()
    }
    static func tap() {
        if Prefs.haptics { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    }
    static func success() {
        if Prefs.haptics { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    }
}
