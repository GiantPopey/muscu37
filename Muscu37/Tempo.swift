import Foundation

/// Séries automatiques en 3/7 : tempo appris (secondes par répétition), exercice par exercice.
/// Échantillon = durée d'une série / répétitions, ramené à la série de 3 (chaque série suivante compte 5 % de plus).
/// Rangé dans UserDefaults ; copié dans les sauvegardes automatiques et l'export (champ « tempo »).
enum Tempo {
    static let defaut = 4.0
    private static let cle = "tempo37"
    private static let garde = 30
    /// Séries prises en compte : assez peu pour suivre un changement de rythme en 3 séries
    private static let recentes = 5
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

    /// Copie ou import : identifiants valides, valeurs plausibles, 30 dernières par exercice
    static func nettoyer(_ t: [String: [Double]]) -> [String: [Double]] {
        var r: [String: [Double]] = [:]
        for (x, v) in t where P.validId(x) && r.count < 300 {
            let ok = v.filter { (1.2...10).contains($0) }.suffix(garde)
            if !ok.isEmpty { r[x] = Array(ok) }
        }
        return r
    }

    static func remplacer(_ t: [String: [Double]]) { UserDefaults.standard.set(nettoyer(t), forKey: cle) }

    /// « Réinitialiser le tempo appris » : tout repart de 4 s, réglage − / + compris
    static func reinitialiser() {
        UserDefaults.standard.removeObject(forKey: cle)
        UserDefaults.standard.removeObject(forKey: "tempoAdj")
    }

    /// Un seul exercice : il repart du tempo de sa partie du corps (`depart`), puis réapprend
    static func reinitialiser(_ x: String) {
        var e = echantillons(); e[x] = nil
        UserDefaults.standard.set(e, forKey: cle)
    }

    /// Tempo d'un exercice s'il oubliait ses propres séries
    static func depart(_ x: String, _ e: [String: [Double]] = echantillons()) -> Double {
        var e = e; e[x] = nil
        return secondes(x, e)
    }

    /// Partie du corps de l'exercice (haut, bas ou abdos), pour le tempo de départ d'un exercice nouveau
    static func famille(_ x: String) -> [String] {
        guard let i = P.groups.firstIndex(where: { $0.ex.contains(x) }) else { return [] }
        let parts = [0...3, 4...4, 5...5]   // Pecs, Dos, Épaules, Bras | Jambes | Abdos
        guard let r = parts.first(where: { $0.contains(i) }) else { return [] }
        return r.flatMap { P.groups[$0].ex }
    }

    /// L'exercice a déjà été chronométré (sinon : série d'étalonnage proposée)
    static func connu(_ x: String) -> Bool { !(echantillons()[x] ?? []).isEmpty }

    /// Aucun exercice chronométré : la série d'étalonnage est proposée, une seule fois en tout
    static var vierge: Bool { echantillons().values.allSatisfy(\.isEmpty) }

    /// « Plus lent » ou « Plus vite » : tout le tempo appris de l'exercice suit ; rien d'appris, il part du rythme supposé
    static func corriger(_ x: String, plusVite: Bool, ajuste a: Double = 0, dans e: inout [String: [Double]]) {
        let v = e[x] ?? []
        e[x] = (v.isEmpty ? [secondes(x, e, ajuste: 0)] : v).map { min(max($0 * (plusVite ? 0.87 : 1.15), 1.5 - a, 1.2), 8 - a, 10) }   // mêmes bornes que `secondes`
    }
    static func corriger(_ x: String, plusVite: Bool) {
        var e = echantillons()
        corriger(x, plusVite: plusVite, ajuste: ajuste, dans: &e)
        UserDefaults.standard.set(e, forKey: cle)
    }

    static func median(_ v: some Sequence<Double>) -> Double? {
        let s = v.sorted(), m = s.count / 2
        guard !s.isEmpty else { return nil }
        return s.count % 2 == 0 ? (s[m - 1] + s[m]) / 2 : s[m]
    }

    /// Tempo de l'exercice : le sien, sinon celui de sa partie du corps, sinon celui de tous les exercices en 3/7, sinon 4 s ; plus le réglage
    static func secondes(_ x: String, _ e: [String: [Double]] = echantillons(), ajuste a: Double = ajuste) -> Double {
        let base = median((e[x] ?? []).suffix(recentes)) ?? median(famille(x).flatMap { e[$0] ?? [] })
            ?? median(e.values.flatMap { $0 }) ?? defaut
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
    /// Le réglage « − / + » est retiré : `secondes` l'ajoute déjà, il ne doit pas compter deux fois.
    static func noter(_ x: String, secondes s: Double, reps n: Int, ajuste a: Double = 0, dans e: inout [String: [Double]]) {
        guard n > 0 else { return }
        let v = s / Double(n) / pow(1.05, Double(n - 3))
        guard (1.2...10).contains(v) else { return }
        e[x, default: []].append(min(max(v - a, 1.2), 10))
        if e[x]!.count > garde { e[x]!.removeFirst(e[x]!.count - garde) }
    }

    static func noter(_ x: String, secondes s: Double, reps n: Int) {
        var e = echantillons()
        noter(x, secondes: s, reps: n, ajuste: ajuste, dans: &e)
        UserDefaults.standard.set(e, forKey: cle)
    }
}
