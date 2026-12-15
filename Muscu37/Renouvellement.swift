import Foundation

/// Installation gratuite (SideStore) : la signature de l'app expire au bout de 7 jours.
/// On lit la date d'expiration dans le profil embarqué et on prévient avant, pour penser à ouvrir SideStore.
enum Renouvellement {
    static let prefix = "renouvellement-"
    /// Heures avant l'expiration
    static let before: [Double] = [48, 24, 3]

    /// Date d'expiration de la signature (nil sur le simulateur ou une installation sans profil)
    static func expiration(bundle: Bundle = .main) -> Date? {
        guard let url = bundle.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else { return nil }
        return parse(data)
    }

    /// Le profil est un plist signé : on extrait la partie XML et sa clé ExpirationDate
    static func parse(_ data: Data) -> Date? {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex) else { return nil }
        let xml = data.subdata(in: start.lowerBound..<end.upperBound)
        let plist = try? PropertyListSerialization.propertyList(from: xml, format: nil) as? [String: Any]
        return plist?["ExpirationDate"] as? Date
    }

    static func reschedule(now: Date = Date()) {
        guard !Store.isUITest else { return }
        before.indices.forEach { Notif.cancel(prefix + String($0)) }
        guard let exp = expiration(), exp > now else { return }
        let when = exp.formatted(.dateTime.weekday(.wide).hour().minute())
        for (i, h) in before.enumerated() {
            let fire = exp.addingTimeInterval(-h * 3600)
            guard fire > now else { continue }
            let body = i == before.count - 1
                ? String(localized: "Muscu 3/7 expire dans 3 h (\(when)). Active LocalDevVPN puis ouvre SideStore pour la renouveler.")
                : String(localized: "Muscu 3/7 expire \(when). Active LocalDevVPN puis ouvre SideStore pour la renouveler : tes données restent intactes.")
            Notif.schedule(id: prefix + String(i), at: fire, title: String(localized: "Renouveler l'app"), body: body,
                           sound: Prefs.sound ? .default : nil, urgent: i == before.count - 1)
        }
    }
}
