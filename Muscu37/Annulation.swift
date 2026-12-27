import CoreMotion
import SwiftUI

/// Ce qu'une suppression ou une restauration change : assez pour revenir juste avant
struct Instantane: Codable {
    var program: [Day]?
    var drafts: [String: Draft]
    var coach: CoachSave?
    var abandon: Abandon?
    var empreinte: Data? {
        let e = JSONEncoder(); e.outputFormatting = .sortedKeys
        return try? e.encode(self)
    }
}

extension Store {
    var instantane: Instantane { Instantane(program: data.program, drafts: data.drafts, coach: data.coach, abandon: data.abandon) }

    func rendre(_ i: Instantane) {
        data.program = i.program; data.drafts = i.drafts; data.coach = i.coach; data.abandon = i.abandon
        applyProgram()
        save()
        Rattrapage.reschedule(self)
    }
}

/// Dernière suppression ou restauration, annulable pendant 10 secondes
struct Annulation: Identifiable {
    let id = UUID()
    let titre: String
    let avant: Instantane
    let apres: Data?
}

extension UIState {
    /// Fait l'action, puis propose de l'annuler
    @MainActor func annulable(_ titre: String, _ store: Store, _ action: () -> Void) {
        let avant = store.instantane
        action()
        withAnimation(.snappy) { annulation = Annulation(titre: titre, avant: avant, apres: store.instantane.empreinte) }
    }

    @MainActor func annuler(_ store: Store) {
        guard let a = annulation else { return }
        withAnimation(.snappy) {
            annulation = nil
            // Quelque chose d'autre a été noté depuis : on n'efface rien
            guard store.instantane.empreinte == a.apres else { return Haptics.missing() }
            store.rendre(a.avant)
            Haptics.success()
        }
    }
}

/// « Étape retirée · Annuler » : le bouton, ou un coup sec du téléphone vers la gauche
struct AnnulationBar: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    let annulation: Annulation
    @State private var capteur = Capteur()

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(annulation.titre).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                if capteur.present {
                    Text("Ou un coup sec du téléphone vers la gauche").font(.caption).foregroundStyle(Color(hex: 0xC8C8CD)).lineLimit(1).minimumScaleFactor(0.8)
                }
            }
            Spacer(minLength: 4)
            Button(String(localized: "annuler-geste", defaultValue: "Annuler")) { ui.annuler(store) }
                .buttonStyle(CapsuleRouge(doux: true)).accessibilityIdentifier("annuler-geste")
        }
        .padding(.leading, 18).padding(.trailing, 8).padding(.vertical, 8)
        .background(Capsule().fill(Color(hex: 0x1C1C1E)))
        .task(id: annulation.id) {
            capteur.ecouter { ui.annuler(store) }
            try? await Task.sleep(for: .seconds(10))
            if !Task.isCancelled, ui.annulation?.id == annulation.id { withAnimation(.snappy) { ui.annulation = nil } }
        }
        .onDisappear { capteur.arreter() }
    }
}

/// Un coup sec de droite à gauche : le téléphone part à gauche, puis s'arrête net
struct CoupSec {
    private var parti: Double?
    private var droite = -1.0

    /// Accélération sans la pesanteur, en g ; x vers la droite de l'écran, t en secondes
    mutating func lire(x: Double, y: Double, z: Double, t: Double) -> Bool {
        if let p = parti, t - p > 0.35 { parti = nil }
        if x > 0.7 {
            let oui = parti != nil
            parti = nil; droite = t
            return oui
        }
        // Surtout de côté, et pas le retour d'un mouvement vers la droite
        if parti == nil, x < -1.2, -x > 1.4 * max(abs(y), abs(z)), t - droite > 0.3 { parti = t }
        return false
    }
}

/// Le capteur de mouvement n'écoute que pendant ces 10 secondes ; coupé avec « Secouer pour annuler » dans les réglages de l'iPhone
@MainActor
final class Capteur {
    private let m = CMMotionManager()
    private var coup = CoupSec()
    var present: Bool { m.isDeviceMotionAvailable && UIAccessibility.isShakeToUndoEnabled }

    func ecouter(_ faire: @escaping @MainActor () -> Void) {
        arreter()
        guard present else { return }
        coup = CoupSec()
        m.deviceMotionUpdateInterval = 0.01
        m.startDeviceMotionUpdates(to: .main) { [weak self] d, _ in
            guard let d else { return }
            // iOS donne l'accélération à l'envers du mouvement (vérifié sur l'iPhone le 27/12) : x est retourné
            let a = d.userAcceleration, t = d.timestamp
            MainActor.assumeIsolated {
                guard let self, self.m.isDeviceMotionActive, self.coup.lire(x: -a.x, y: a.y, z: a.z, t: t) else { return }
                self.arreter()
                faire()
            }
        }
    }

    func arreter() { if m.isDeviceMotionActive { m.stopDeviceMotionUpdates() } }
}
