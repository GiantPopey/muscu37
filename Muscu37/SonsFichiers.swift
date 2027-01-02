import Foundation
import UserNotifications

/// Fichiers WAV : répétés, mélangés, décompte, son des notifications
extension SoundKit {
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
