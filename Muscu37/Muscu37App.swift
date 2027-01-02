import SwiftUI
import UserNotifications
import UIKit

final class NotifDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotifDelegate()
    // App ouverte : le son et la vibration sont joués par l'app elle-même,
    // sauf « Tu es toujours là ? » qui s'affiche aussi en bannière.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler(notification.request.identifier == "presence" ? [.banner, .sound, .list] : [])
    }

    /// Boutons de la notification « Tu es toujours là ? »
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let id = response.notification.request.identifier, action = response.actionIdentifier
        Task { @MainActor in
            // Absence qui commence demain : « Non » l'annule, « Oui » ou pas de réponse la garde
            if id.hasPrefix(Absences.prefix), action == "non" {
                Store.shared.removeAbsence(String(id.dropFirst(Absences.prefix.count)))
            }
            if id.hasPrefix(RappelSerie.prefix) {
                Store.shared.ouverture = action == "glacon" ? .glacon : action == "demarrer" ? .seance : nil
            }
            if id == "presence" {
                let e = CoachEngine.shared
                if action == "finir" { e.finishSession() } else { e.stillHere() }
                if action == UNNotificationDefaultActionIdentifier { e.minimized = false }
            }
            completionHandler()
        }
    }

    static func registerCategories() {
        let ici = UNNotificationAction(identifier: "ici", title: String(localized: "Je suis là"), options: [])
        let finir = UNNotificationAction(identifier: "finir", title: String(localized: "Terminer la séance"), options: [.foreground])
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(identifier: "presence", actions: [ici, finir], intentIdentifiers: [], options: []),
            Absences.actions, RappelSerie.actions
        ])
    }
}

enum Notif {
    static func schedule(id: String, at date: Date, title: String, body: String, sound: UNNotificationSound?, urgent: Bool, category: String? = nil) {
        let wait = date.timeIntervalSinceNow
        guard wait > 0.5 else { return }
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        c.sound = sound
        // Urgente : sonne même pendant un mode Concentration (si l'utilisateur l'autorise)
        if urgent { c.interruptionLevel = .timeSensitive }
        if let category { c.categoryIdentifier = category }
        let t = UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: t))
    }
    static func cancel(_ id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}

func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

/// Refuse les claviers tiers : ils pourraient lire ce qui est saisi (OWASP MASVS-PLATFORM).
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     shouldAllowExtensionPointIdentifier extensionPointIdentifier: UIApplication.ExtensionPointIdentifier) -> Bool {
        extensionPointIdentifier != .keyboard
    }
}

@main
struct Muscu37App: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store = Store.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Store.shared.closeStaleDrafts()
        UNUserNotificationCenter.current().delegate = NotifDelegate.shared
        NotifDelegate.registerCategories()
        // Pendant les tests automatiques : données vierges, pas de demande d'autorisation.
        if !Store.isUITest {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        } else if !ProcessInfo.processInfo.arguments.contains("-probe") {
            // Tests de parcours : transitions UIKit (feuilles, navigation) instantanées, résultats plus stables.
            // Pas pour la mesure de fluidité (-probe), qui doit voir l'app telle qu'elle est.
            UIView.setAnimationsEnabled(false)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(T.accent)
                .preferredColorScheme(.light)
                .onAppear {
                    // Tests de parcours : animations SwiftUI jouées 4 fois plus vite (elles se terminent quand même,
                    // avec leurs fins d'animation) ; pas pour la mesure de fluidité (-probe)
                    if !Store.isUITest { Task { await Sante.shared.reprendreDirect { store.openSession() != nil } } }
                    guard Store.isUITest, !ProcessInfo.processInfo.arguments.contains("-probe") else { return }
                    for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
                        for w in scene.windows { w.layer.speed = 4 }
                    }
                }
                .onChange(of: scenePhase) { _, phase in
                    guard !Store.isUITest else { return }
                    if phase == .active {
                        // Séance ouverte depuis plus de 6 h pendant que l'app dormait : enregistrée et fermée
                        let e = CoachEngine.shared
                        if e.active, !store.draft(e.dayId, e.week).isOpen() { e.quit(auto: true) }
                        if !e.active { store.closeStaleDrafts() }
                        SoundKit.shared.reveiller()
                        store.choisirDefi()
                        RappelPlanner.reschedule(store.data.rappels)
                        Relances.reschedule(store)
                        Renouvellement.reschedule()
                        Task { await Sante.shared.syncWeights(into: store) }
                        Sante.shared.retirerEnAttente()
                        Task { await Sante.shared.controler(store) }
                    } else if phase == .background {
                        Relances.reschedule(store)
                    }
                }
        }
    }
}
