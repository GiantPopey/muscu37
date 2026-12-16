import SwiftUI
import UIKit

/// Concentration « Sport » pendant la séance.
/// iOS ne laisse aucune app changer la Concentration : on passe par un raccourci de l'utilisateur
/// (app Raccourcis), appelé avec « on » au début de la séance et « off » à la fin.
/// Le raccourci active Sport jusqu'à « maintenant + 3 h » : il s'éteint seul si la séance n'est pas terminée.
enum SportFocus {
    private static let ud = UserDefaults.standard
    static var enabled: Bool { ud.bool(forKey: "focusSport") }
    static var shortcut: String { ud.string(forKey: "focusShortcut") ?? "Muscu Sport" }
    /// Date d'activation, pour ne pas rappeler le raccourci deux fois
    private static var since: Double {
        get { ud.double(forKey: "focusSince") }
        set { ud.set(newValue, forKey: "focusSince") }
    }
    static let maxDuration: TimeInterval = 3 * 3600

    @MainActor static func on() {
        guard enabled, since == 0 else { return }
        if run("on") { since = Date().timeIntervalSince1970 }
    }

    @MainActor static func off() {
        let t = since
        guard t > 0 else { return }
        since = 0
        // Plus de 3 h : le raccourci a déjà rendu la main, inutile d'ouvrir Raccourcis
        guard enabled, Date().timeIntervalSince1970 - t < maxDuration else { return }
        run("off")
    }

    /// Au retour dans l'app après plus de 3 h : on oublie l'activation (le raccourci l'a déjà coupée)
    @MainActor static func expire(now: Date = Date()) {
        if since > 0, now.timeIntervalSince1970 - since >= maxDuration { since = 0 }
    }

    @MainActor @discardableResult
    private static func run(_ arg: String) -> Bool {
        guard !Store.isUITest, UIApplication.shared.applicationState == .active,
              let url = url(arg) else { return false }
        UIApplication.shared.open(url)
        return true
    }

    static func url(_ arg: String, shortcut: String = SportFocus.shortcut) -> URL? {
        var c = URLComponents(string: "shortcuts://x-callback-url/run-shortcut")
        c?.queryItems = [
            URLQueryItem(name: "name", value: shortcut),
            URLQueryItem(name: "input", value: "text"),
            URLQueryItem(name: "text", value: arg),
            URLQueryItem(name: "x-success", value: "muscu37://"),
            URLQueryItem(name: "x-cancel", value: "muscu37://"),
            URLQueryItem(name: "x-error", value: "muscu37://")
        ]
        return c?.url
    }
}

/// Réglage et mode d'emploi du raccourci
struct SportFocusSettings: View {
    @AppStorage("focusSport") private var enabled = false
    @AppStorage("focusShortcut") private var shortcut = "Muscu Sport"

    var body: some View {
        Section {
            Toggle("Concentration Sport pendant la séance", isOn: $enabled)
                .accessibilityIdentifier("focus-sport")
            if enabled {
                TextField("Nom du raccourci", text: $shortcut)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("Tester le raccourci") { if let u = SportFocus.url("on", shortcut: shortcut) { UIApplication.shared.open(u) } }
            }
        } header: {
            Text("Concentration")
        } footer: {
            Text("iOS ne permet pas à une app d'activer une Concentration : elle passe par un raccourci. Dans l'app Raccourcis, crée « \(shortcut) » : Si « Entrée du raccourci » est « on » → Activer Sport jusqu'à (Date actuelle + 3 heures) ; sinon → Désactiver Sport. L'app ouvre Raccourcis une seconde au début et à la fin de la séance, puis revient. Sans fin de séance, Sport s'arrête seul après 3 h, même si la séance peut rester ouverte jusqu'à 6 h.")
        }
    }
}
