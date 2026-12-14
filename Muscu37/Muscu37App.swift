import SwiftUI
import UserNotifications
import AVFoundation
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

enum Prefs {
    static var sound: Bool { UserDefaults.standard.object(forKey: "sound") as? Bool ?? true }
    static var haptics: Bool { UserDefaults.standard.object(forKey: "haptics") as? Bool ?? true }
}

/// Bip court qui baisse la musique (Spotify, etc.) le temps du son, puis la remet.
final class Beeper: NSObject, AVAudioPlayerDelegate {
    static let shared = Beeper()
    private var player: AVAudioPlayer?

    func play(force: Bool = false) {
        guard force || Prefs.sound,
              let url = Bundle.main.url(forResource: "beep", withExtension: "wav") else { return }
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .default, options: [.duckOthers])
        try? s.setActive(true)
        player = try? AVAudioPlayer(contentsOf: url)
        player?.delegate = self
        player?.play()
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}

enum Notif {
    static func schedule(id: String, at date: Date, title: String, body: String) {
        let wait = date.timeIntervalSinceNow
        guard wait > 0.5 else { return }
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        c.sound = Prefs.sound ? .default : nil
        let t = UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: t))
    }
    static func cancel(_ id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}

enum Haptics {
    static func alert() {
        if Prefs.haptics { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        Beeper.shared.play()
    }
    static func tap() {
        if Prefs.haptics { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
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
    @State private var store = Store()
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
            TabView {
                SessionView()
                    .tabItem { Label("Séance", systemImage: "dumbbell.fill") }
                ProgressScreen()
                    .tabItem { Label("Progrès", systemImage: "chart.xyaxis.line") }
            }
            .environment(store)
            .onChange(of: scenePhase) { _, phase in
                if phase == .active && !Store.isUITest {
                    RappelPlanner.reschedule(store.data.rappels)
                    Task { await Sante.shared.syncWeights(into: store) }
                }
            }
        }
    }
}
