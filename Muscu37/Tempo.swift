import Foundation

/// Séries automatiques en 3/7 : tempo appris (secondes par répétition), exercice par exercice.
/// Échantillon = durée d'une série / répétitions, ramené à la série de 3 (chaque série suivante compte 5 % de plus).
/// shortcut: rangé dans UserDefaults, pas dans la sauvegarde ; se réapprend en une séance après une réinstallation.
enum Tempo {
    static let defaut = 4.0
    private static let cle = "tempo37"
    private static let garde = 30
    /// Option partagée par le réglage et l'interrupteur « Auto » du coach
    static var auto: Bool {
        get { UserDefaults.standard.bool(forKey: "auto37") }
        set { UserDefaults.standard.set(newValue, forKey: "auto37") }
    }
    /// Réglage « − / + » : décalage en secondes par répétition (pas de 0,5 s)
    static var ajuste: Double { min(max(UserDefaults.standard.double(forKey: "tempoAdj"), -2), 2) }

    static func echantillons(_ d: UserDefaults = .standard) -> [String: [Double]] {
        d.dictionary(forKey: cle) as? [String: [Double]] ?? [:]
    }

    /// L'exercice a déjà été chronométré (sinon : série d'étalonnage proposée)
    static func connu(_ x: String) -> Bool { !(echantillons()[x] ?? []).isEmpty }

    static func median(_ v: [Double]) -> Double? {
        guard !v.isEmpty else { return nil }
        let s = v.sorted(), m = s.count / 2
        return s.count % 2 == 0 ? (s[m - 1] + s[m]) / 2 : s[m]
    }

    /// Tempo de l'exercice : le sien, sinon la moyenne de tous les exercices en 3/7, sinon 4 s ; plus le réglage
    static func secondes(_ x: String, _ e: [String: [Double]] = echantillons(), ajuste a: Double = ajuste) -> Double {
        let base = median(e[x] ?? []) ?? median(e.values.flatMap { $0 }) ?? defaut
        return min(max(base + a, 1.5), 8)
    }

    /// Tempo de tous les exercices (réglages)
    static func global(ajuste a: Double = ajuste) -> Double { secondes("", ajuste: a) }

    /// Durée d'une série de n répétitions (5 % de plus par série au-delà de 3, pour la fatigue)
    static func duree(_ x: String, reps n: Int, _ e: [String: [Double]] = echantillons(), ajuste a: Double = ajuste) -> Double {
        Double(n) * secondes(x, e, ajuste: a) * pow(1.05, Double(n - 3))
    }

    /// Série chronométrée (« Fait » à la main, fin automatique, fin plus tôt) : un échantillon de plus.
    /// Valeurs aberrantes (téléphone oublié, série touchée par erreur) écartées.
    static func noter(_ x: String, secondes s: Double, reps n: Int, dans e: inout [String: [Double]]) {
        guard n > 0 else { return }
        let v = s / Double(n) / pow(1.05, Double(n - 3))
        guard (1.2...10).contains(v) else { return }
        e[x, default: []].append(v)
        if e[x]!.count > garde { e[x]!.removeFirst(e[x]!.count - garde) }
    }

    static func noter(_ x: String, secondes s: Double, reps n: Int) {
        var e = echantillons()
        noter(x, secondes: s, reps: n, dans: &e)
        UserDefaults.standard.set(e, forKey: cle)
    }
}
