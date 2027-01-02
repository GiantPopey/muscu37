import SwiftUI

enum RevealMode { case full, near, hint, shadow }

/// Médaillon d'un rang : le personnage sort du cadre ; ombre floue tant qu'il n'est pas débloqué.
/// Immobile par défaut ; un toucher lui fait prendre sa pose : relâché → _mid1 → _mid2 → _pose en coupes franches
/// (environ 12 images/s, comme un anime), pose tenue quelques secondes, puis retour.
/// Un simple toucher : le défilement de la page n'est jamais bloqué (aucun glisser ni appui long ici).
struct RankBadge: View {
    let rank: Rank
    var size: CGFloat = 150
    /// Sur la route (planche 74) : bord uni de 7 points, sans ombre, personnage un peu plus petit
    var route = false
    /// Bord uni de chaque rang sur la route
    private static let bords: [UInt32] = [0x6F6F6A, 0x8A7A5A, 0xA06A30, 0x9AA0A8, 0x1F9D74, 0x3365C3, 0x8446CE, 0xD4A225, 0xCA2D4C, 0xFF7100]
    var mode: RevealMode = .full
    /// Badge visible à l'écran (la pose s'arrête quand il sort de l'écran)
    var live: Bool = true
    @State private var taps = 0
    /// Image affichée : 0 = relâché, puis les étapes de la pose
    @State private var frame = 0
    @State private var back: Task<Void, Never>?

    var body: some View {
        medaillon
        .keyframeAnimator(initialValue: BoomValues(), trigger: taps) { v, k in
            v.scaleEffect(k.scale).rotationEffect(.degrees(k.angle))
        } keyframes: { _ in
            KeyframeTrack(\.scale) {
                SpringKeyframe(1.22, duration: 0.18)
                SpringKeyframe(0.94, duration: 0.18)
                SpringKeyframe(1.0, duration: 0.3)
            }
            KeyframeTrack(\.angle) {
                LinearKeyframe(-8, duration: 0.15)
                LinearKeyframe(6, duration: 0.18)
                SpringKeyframe(0, duration: 0.3)
            }
        }
        .overlay { if taps > 0 { Burst(trigger: taps, size: size) } }
        .contentShape(Circle())
        .onTapGesture {
            poser()
        }
        .onChange(of: live) { _, v in if !v { back?.cancel(); show(0) } }
        .onDisappear { back?.cancel(); show(0) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(mode == .full ? String(localized: "Rang \(rank.name)") : String(localized: "Rang \(rank.name), pas encore dévoilé"))
        .accessibilityAddTraits(mode == .full ? .isButton : [])
        .accessibilityIdentifier("rang-\(rank.id)")
    }

    private var medaillon: some View {
        ZStack {
            Circle()
                .fill(route ? AnyShapeStyle(Color(hex: Self.bords[rank.id - 1])) : AnyShapeStyle(LinearGradient(colors: [rank.ring.0, rank.ring.1], startPoint: .topLeading, endPoint: .bottomTrailing)))
            Circle()
                .fill(mode == .full ? Color.white : Color(hex: 0xECEAE4))
                .padding(route ? 7 : 8)
        }
        .frame(width: size, height: size)
        // Ombre douce préparée une fois pour toutes (une vraie ombre se recalculait pour chaque médaillon)
        .background { if !route { Image("medaillon_ombre").resizable().frame(width: size * 1.4, height: size * 1.4) } }
        // Le personnage est posé par-dessus : il dépasse du médaillon sans jamais agrandir le cercle
        .overlay { art }
        .overlay {
            if mode == .full && rank.id >= 5 {
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: "sparkle").font(.system(size: 13)).foregroundStyle(Color(hex: 0xFFE08A))
                        .offset(x: [-size * 0.42, size * 0.38, size * 0.44][i], y: [-size * 0.30, -size * 0.40, size * 0.25][i])
                }
            }
        }
        .background {
            // Halo fixe des grands rangs
            if mode == .full && rank.id >= 7 {
                Circle().fill(RadialGradient(colors: [Color(hex: 0xFFD76E).opacity(0.75), .clear], center: .center, startRadius: size * 0.42, endRadius: size * 0.62))
                    .frame(width: size * 1.3, height: size * 1.3)
            }
        }
    }

    /// Joue la pose du personnage
    private func poser() {
        guard mode == .full else { return }
        taps += 1
        Haptics.tap()
        let n = frames.count - 1
        guard n > 0 else { return }
        back?.cancel()
        back = Task { @MainActor in
            // Montée image par image, pose tenue, puis redescente
            for i in max(frame, 1)...n {
                show(i)
                try? await Task.sleep(for: .milliseconds(85))
                if Task.isCancelled { return }
            }
            try? await Task.sleep(for: .seconds(2.2))
            for i in stride(from: n - 1, through: 0, by: -1) {
                if Task.isCancelled { return }
                show(i)
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    /// Images de l'animation présentes dans l'app (les rangs 1 à 3 n'ont que l'image relâchée)
    private var frames: [String] { RankArt.frames(rank.image) }

    /// Coupe franche, sans fondu : un fondu ferait apparaître des bras fantômes
    private func show(_ i: Int) {
        var t = Transaction(); t.disablesAnimations = true
        withTransaction(t) { frame = i }
    }

    @ViewBuilder private var art: some View {
        // Hauteur du personnage : le bébé reste petit, les adultes dépassent largement du médaillon
        let big = route ? (rank.id == 1 ? 128 : 172) * size / 120 : size * RankBadge.scale(rank.id)
        // Pieds posés un peu au-dessus du bas du cercle
        let dy = size * (route ? 50.0 / 120 : 0.41) - big / 2
        switch mode {
        case .full:
            RankArt.image(frames[min(frame, frames.count - 1)]).resizable().scaledToFit()
                .frame(width: big, height: big)
                .offset(y: dy)
        case .near, .hint, .shadow:
            // Versions floutées calculées une fois pour toutes (marge de 12,5 % de chaque côté)
            RankArt.image(rank.image + (mode == .near ? "_near" : mode == .hint ? "_hint" : "_shadow"))
                .resizable().scaledToFit().frame(width: big * 1.25, height: big * 1.25)
                .offset(y: dy)
                .opacity(route && mode == .shadow ? 0.55 : 1)
        }
    }

    static func scale(_ id: Int) -> CGFloat { id == 1 ? 1.18 : 1.6 }
}

struct BoomValues {
    var scale: CGFloat = 1
    var angle: Double = 0
}

/// Gerbe de confettis au toucher d'un badge
struct Burst: View {
    let trigger: Int
    let size: CGFloat
    @State private var go = false
    private let colors: [Color] = [T.accent, Color(hex: 0xF2C230), Color(hex: 0x7FD3EE), .white]
    var body: some View {
        ZStack {
            Circle().strokeBorder(Color(hex: 0xF2C230), lineWidth: 6)
                .scaleEffect(go ? 1.6 : 0.6).opacity(go ? 0 : 0.9)
            ForEach(0..<12, id: \.self) { i in
                let a = Double(i) / 12 * 2 * .pi
                Circle().fill(colors[i % colors.count]).frame(width: 10, height: 10)
                    .offset(x: go ? cos(a) * size * 0.75 : 0, y: go ? sin(a) * size * 0.75 : 0)
                    .opacity(go ? 0 : 1)
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger, initial: true) { _, _ in
            go = false
            withAnimation(.easeOut(duration: 0.7)) { go = true }
        }
    }
}

/// Images des rangs décodées à l'avance (au lancement), pour une ouverture instantanée de l'onglet
enum RankArt {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var cache: [String: UIImage] = [:]

    static func image(_ name: String) -> Image {
        lock.lock(); let ui = cache[name]; lock.unlock()
        if let ui { return Image(uiImage: ui) }
        return Image(name)
    }

    /// Images de l'animation d'un rang, dans l'ordre : relâché, intermédiaires, pose
    /// Liste fixe (aucune recherche d'image pendant l'affichage) : les rangs 4 à 10 ont 2 intermédiaires et une pose
    static func frames(_ base: String) -> [String] {
        guard let k = Int(base.dropFirst(4)), k >= 4 else { return [base] }
        return [base] + ["_mid1", "_mid2", "_pose"].map { base + $0 }
    }

    /// L'image existe-t-elle dans l'app ?
    nonisolated(unsafe) private static var known: [String: Bool] = [:]
    static func exists(_ name: String) -> Bool {
        lock.lock(); let k = known[name] ?? (cache[name] != nil ? true : nil); lock.unlock()
        if let k { return k }
        let found = UIImage(named: name) != nil
        lock.lock(); known[name] = found; lock.unlock()
        return found
    }

    static func preload() {
        // D'abord ce qui s'affiche à l'ouverture de l'onglet, ensuite les images de pose (utiles seulement au toucher)
        var names: [String] = []
        for r in Ranks.list { names += [r.image, r.image + "_near", r.image + "_hint", r.image + "_shadow"] }
        for r in Ranks.list { names += frames(r.image).dropFirst() }
        let all = names
        Task.detached(priority: .utility) {
            for n in all {
                guard let ui = UIImage(named: n)?.preparingForDisplay() else { continue }
                lock.lock(); cache[n] = ui; lock.unlock()
            }
        }
    }
}
