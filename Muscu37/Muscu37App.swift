import SwiftUI
import UserNotifications
import UIKit

final class NotifDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotifDelegate()
    // App ouverte : le son et la vibration sont joués par l'app elle-même.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([])
    }
}

enum Notif {
    static func schedule(id: String, at date: Date, title: String, body: String, sound: UNNotificationSound?, urgent: Bool) {
        let wait = date.timeIntervalSinceNow
        guard wait > 0.5 else { return }
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        c.sound = sound
        // Urgente : sonne même pendant un mode Concentration (si l'utilisateur l'autorise)
        if urgent { c.interruptionLevel = .timeSensitive }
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
        UNUserNotificationCenter.current().delegate = NotifDelegate.shared
        // Pendant les tests automatiques : données vierges, pas de demande d'autorisation.
        if !Store.isUITest {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(T.accent)
                .preferredColorScheme(.light)
                .onChange(of: scenePhase) { _, phase in
                    guard !Store.isUITest else { return }
                    if phase == .active {
                        RappelPlanner.reschedule(store.data.rappels)
                        Relances.reschedule(store)
                        Task { await Sante.shared.syncWeights(into: store) }
                    } else if phase == .background {
                        Relances.reschedule(store)
                    }
                }
        }
    }
}
