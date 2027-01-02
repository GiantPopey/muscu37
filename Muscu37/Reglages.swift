import Foundation

/// Réglages de l'app (UserDefaults) copiés dans les sauvegardes et l'export.
/// Pas « Connecter à Santé » ni les autorisations : elles se redonnent sur chaque téléphone.
enum Reglages {
    static let cles = ["auto37", "haptics", "idleMin", "liveWorkout", "memoAlong", "memoEdge", "memoVisible", "recapDimanche",
                       "relDays", "relName", "relOn", "relTone", "rewAnim", "rewSound", "sndChoice", "sndCountdown",
                       "sndDuck", "sndRepeats", "sound", "tempoAdj", "voixCoach", "voixEncouragements", "warmup"]

    /// Une valeur de réglage : oui/non, nombre ou texte court
    enum Valeur: Codable, Equatable {
        case b(Bool), n(Double), s(String)
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let v = try? c.decode(Bool.self) { self = .b(v) }
            else if let v = try? c.decode(Double.self) { self = .n(v) }
            else { self = .s(try c.decode(String.self)) }
        }
        func encode(to encoder: Encoder) throws {
            var c = encoder.singleValueContainer()
            switch self { case .b(let v): try c.encode(v); case .n(let v): try c.encode(v); case .s(let v): try c.encode(v) }
        }
        var objet: Any {
            switch self {
            case .b(let v): return v
            case .n(let v): return v
            case .s(let v): return v
            }
        }
    }

    static func lire(_ u: UserDefaults = .standard) -> [String: Valeur] {
        var r: [String: Valeur] = [:]
        for k in cles {
            switch u.object(forKey: k) {
            case let v as NSNumber where CFGetTypeID(v) == CFBooleanGetTypeID(): r[k] = .b(v.boolValue)
            case let v as NSNumber: r[k] = .n(v.doubleValue)
            case let v as String: r[k] = .s(v)
            default: break
            }
        }
        return r
    }

    /// Copie ou import : clés connues seulement, nombres plausibles, textes courts
    static func nettoyer(_ r: [String: Valeur]) -> [String: Valeur] {
        r.filter { k, v in
            guard cles.contains(k) else { return false }
            switch v {
            case .b: return true
            case .n(let d): return d.isFinite && abs(d) <= 10_000
            case .s(let s): return s.count <= 40
            }
        }
    }

    static func appliquer(_ r: [String: Valeur], _ u: UserDefaults = .standard) {
        for (k, v) in nettoyer(r) { u.set(v.objet, forKey: k) }
    }

    /// Réinitialiser : chaque réglage revient à sa valeur d'installation
    static func effacer(_ u: UserDefaults = .standard) { for k in cles { u.removeObject(forKey: k) } }
}
