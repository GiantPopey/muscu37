import Foundation

/// Sauvegarde automatique : une copie complète des données (le format de l'app, rien de perdu) dans un dossier
/// choisi une fois dans Fichiers (ex. iCloud Drive › Muscu37), après chaque séance enregistrée. Les 10 dernières sont gardées.
/// Hors de l'app : la copie survit à une suppression ou à une réinstallation de l'app.
enum Sauvegarde {
    static let keep = 10, prefix = "Muscu37-sauvegarde-", maxBytes = 20_000_000
    private static let key = "sauvegardeDossier"

    /// Dossier choisi (signet gardé entre les lancements)
    static var folder: URL? {
        guard let b = UserDefaults.standard.data(forKey: key) else { return nil }
        var stale = false
        guard let u = try? URL(resolvingBookmarkData: b, bookmarkDataIsStale: &stale) else { return nil }
        if stale { remember(u) }
        return u
    }

    /// Dossier choisi dans Fichiers : on garde un signet pour y revenir sans redemander
    @discardableResult static func remember(_ u: URL) -> Bool {
        let ok = u.startAccessingSecurityScopedResource()
        defer { if ok { u.stopAccessingSecurityScopedResource() } }
        guard let b = try? u.bookmarkData() else { return false }
        UserDefaults.standard.set(b, forKey: key)
        return true
    }

    static func forget() { UserDefaults.standard.removeObject(forKey: key) }

    private static func inFolder<T>(_ f: (URL) throws -> T) -> T? {
        guard let u = folder else { return nil }
        let ok = u.startAccessingSecurityScopedResource()
        defer { if ok { u.stopAccessingSecurityScopedResource() } }
        return try? f(u)
    }

    private static func copies(in u: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: u, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix(prefix) && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    /// Copies présentes, la plus récente d'abord
    static func list() -> [URL] { inFolder(copies) ?? [] }

    /// Date lisible d'une copie, d'après son nom
    static func date(_ u: URL) -> Date? {
        stampFormat.date(from: String(u.deletingPathExtension().lastPathComponent.dropFirst(prefix.count)))
    }

    private static let stampFormat: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd-HHmmss"
        return f
    }()

    /// Copie silencieuse en arrière-plan ; un échec ne perd rien (les données restent dans l'app)
    static func write(_ data: DataFile, now: Date = Date()) {
        guard folder != nil, let d = try? JSONEncoder().encode(data) else { return }
        let name = prefix + stampFormat.string(from: now) + ".json"
        Task.detached(priority: .utility) {
            _ = inFolder { u in
                try d.write(to: u.appendingPathComponent(name), options: .atomic)
                for old in try copies(in: u).dropFirst(keep) { try? FileManager.default.removeItem(at: old) }
            }
        }
    }

    /// Lecture d'une copie : taille bornée, puis le décodage de l'app (qui nettoie les valeurs hors limites)
    static func read(_ file: URL) -> DataFile? {
        inFolder { _ -> DataFile? in
            let d = try Data(contentsOf: file)
            guard d.count <= maxBytes else { return nil }
            return try JSONDecoder().decode(DataFile.self, from: d)
        } ?? nil
    }
}
