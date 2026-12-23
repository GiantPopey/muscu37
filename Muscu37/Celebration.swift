import SwiftUI

/// Bandeau « exercice validé » / « étape terminée », en haut de l'écran.
/// Il ne bloque jamais l'écran (aucun toucher intercepté) et disparaît seul après quelques secondes.
struct Banner: Identifiable, Equatable {
    let id = UUID()
    var title: String
    var detail: String
    /// true : XP gagnée (vert) ; false : pas d'XP, avec la raison (gris)
    var earned: Bool
    var seconds: Double = 3
    /// Grande fête (étape terminée) : confettis et jackpot ; sinon (exercice) un tic et une petite vibration
    var party = false
    var icone = "checkmark"

    /// Exercice validé depuis l'écran Aujourd'hui
    static func exercise(_ name: String, state: String) -> Banner {
        let d = state == "ok" ? L("Toutes les séries réussies") : (state == "part" ? L("En partie") : L("Non fait"))
        return Banner(title: String(localized: "\(name) validé"), detail: d, earned: state != "skip", seconds: 2)
    }

    /// Étape terminée : XP gagnée, ou la raison s'il n'y en a pas
    static func step(_ index: Int, xp: Int, reason: String?, records: [String] = []) -> Banner {
        let t = String(localized: "Étape \(index + 1) terminée")
        // L'étape est le vrai jalon : toujours la grande fête, même sans XP (la raison reste affichée)
        if xp > 0 {
            let gain = xp >= Rewards.stepXP + Rewards.perfectStepXP ? String(localized: "+\(xp) XP · tout réussi") : String(localized: "+\(xp) XP")
            // Record battu : il passe en titre, tout de suite, sans attendre la fin de la séance
            if !records.isEmpty { return Banner(title: L("Nouveau record !"), detail: (records + [gain]).joined(separator: " · "), earned: true, party: true) }
            return Banner(title: t, detail: gain, earned: true, party: true)
        }
        return Banner(title: t, detail: String(localized: "Pas d'XP : \(reason ?? L("étape faite trop vite"))"), earned: false, party: true)
    }
}

extension UIState {
    /// Montre le bandeau avec vibration, son façon casino et confettis (selon les réglages)
    @MainActor func celebrate(_ b: Banner) {
        banner = b
        if b.party { Haptics.success(); SoundKit.shared.jackpot() } else { Haptics.tap(); if b.earned { SoundKit.shared.tick() } }
    }
}

struct BannerView: View {
    let banner: Banner
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: banner.icone)
                .font(.system(size: 18, weight: .heavy)).foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Color(hex: banner.icone == "minus" ? 0xC98A00 : 0x28AA5F)))
            VStack(alignment: .leading, spacing: 2) {
                Text(banner.title).font(.headline).foregroundStyle(.white).lineLimit(1)
                Text(banner.detail).font(.subheadline.weight(.medium))
                    .foregroundStyle(banner.earned ? Color(hex: 0x78DC96) : Color(hex: 0xC8C8CD)).lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(Capsule().fill(Color(hex: 0x1C1C1E)))
        .overlay {
            if banner.party && Prefs.rewardAnim { Confetti().allowsHitTesting(false) }
        }
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("bandeau")
    }
}

/// Confettis qui jaillissent du bandeau puis retombent et s'effacent (1,6 s), dessinés dans un Canvas
struct Confetti: View {
    private struct Bit { let x, vx, vy, spin, size: Double; let color: Color }
    private static let colors: [Color] = [Color(hex: 0xE11C3C), Color(hex: 0x28AA5F), Color(hex: 0xF5B800), Color(hex: 0x2F7BF6), .white]
    @State private var start = Date()
    private let bits: [Bit] = (0..<42).map { i in
        Bit(x: Double.random(in: 0.05...0.95), vx: Double.random(in: -60...60), vy: Double.random(in: -260 ... -120),
            spin: Double.random(in: -8...8), size: Double.random(in: 5...9), color: Confetti.colors[i % Confetti.colors.count])
    }
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60)) { tl in
            let t = tl.date.timeIntervalSince(start)
            Canvas { ctx, size in
                guard t < 1.6 else { return }
                let fade = t < 1.0 ? 1 : max(0, 1 - (t - 1.0) / 0.6)
                for b in bits {
                    let x = b.x * size.width + b.vx * t
                    let y = size.height / 2 + b.vy * t + 420 * t * t
                    var c = ctx
                    c.opacity = fade
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .radians(b.spin * t))
                    c.fill(Path(CGRect(x: -b.size / 2, y: -b.size / 4, width: b.size, height: b.size / 2)), with: .color(b.color))
                }
            }
        }
        .frame(height: 220)
        .offset(y: 40)
    }
}
