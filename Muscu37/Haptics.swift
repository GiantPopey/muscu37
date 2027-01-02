import AudioToolbox
import UIKit

/// Vibrations du coach et des gestes
enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let net = UIImpactFeedbackGenerator(style: .medium)
    private static let doux = UIImpactFeedbackGenerator(style: .soft)
    private static let notif = UINotificationFeedbackGenerator()

    @MainActor private static var foreground: Bool { UIApplication.shared.applicationState == .active }

    /// Fin de repos : son de fin et vibration forte
    @MainActor static func alert(sound: Bool = true) {
        if Prefs.haptics {
            if foreground { notif.notificationOccurred(.success) } else { AudioServicesPlaySystemSound(kSystemSoundID_Vibrate) }
        }
        if sound { SoundKit.shared.end() }
    }
    /// Une seconde du décompte : bip court et vibration courte
    @MainActor static func countdown() {
        if Prefs.haptics {
            if foreground { rigid.impactOccurred(intensity: 0.9); rigid.prepare() } else { AudioServicesPlaySystemSound(kSystemSoundID_Vibrate) }
        }
    }
    /// « Tu es toujours là ? » : trois vibrations fortes, même si les vibrations du coach sont coupées
    @MainActor static func presence() {
        for i in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.45) {
                if foreground { notif.notificationOccurred(.warning) } else { AudioServicesPlaySystemSound(kSystemSoundID_Vibrate) }
            }
        }
    }
    /// Ligne glissée : un coup net quand elle passe le cran, un plus doux quand elle le repasse
    @MainActor static func cran(_ passe: Bool) {
        guard Prefs.haptics else { return }
        if passe { net.impactOccurred(intensity: 1); doux.prepare() } else { doux.impactOccurred(intensity: 0.7); net.prepare() }
    }
    @MainActor static func preparerCran() { if Prefs.haptics { net.prepare() } }
    @MainActor static func tap() {
        if Prefs.haptics { light.impactOccurred() }
    }
    /// Charge manquante : vibration d'erreur
    @MainActor static func missing() {
        if Prefs.haptics { notif.notificationOccurred(.error) }
    }
    @MainActor static func success() {
        if Prefs.haptics { notif.notificationOccurred(.success) }
    }
}
