import SwiftUI

/// Récompense à afficher : nouveau niveau, et peut-être nouveau rang
struct RewardEvent: Identifiable, Equatable {
    let id = UUID()
    var avant: Int
    var level: Int
    var newRank: Int?
}

/// Un niveau de plus : « Tourbillon » ; un rang de plus : « Démolition », puis le personnage dans sa nouvelle pose
struct NouveauNiveauView: View {
    let event: RewardEvent
    let onClose: () -> Void
    /// Instant montré, pour les images de test
    var fige: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var debut = Date()
    @State private var atelier = Atelier()

    /// Prépare le dessin à la vraie taille de l'écran, une seule fois
    @MainActor private final class Atelier {
        private var tourbillon: Tourbillon?
        private var demolition: Demolition?
        func dessiner(_ e: RewardEvent, _ ctx: GraphicsContext, _ s: CGSize, _ t: Double) {
            guard s.width > 0, s.height > 0 else { return }
            if e.newRank == nil {
                if tourbillon?.taille != s { tourbillon = Tourbillon("\(e.level)", taille: s) }
                tourbillon?.dessiner(ctx, t)
            } else {
                if demolition?.taille != s { demolition = Demolition(de: "\(e.avant)", a: "\(e.level)", taille: s) }
                demolition?.dessiner(ctx, t)
            }
        }
    }

    private var fin: Double { event.newRank == nil ? Tourbillon.fin : Demolition.fin }
    /// Sans animation : la dernière image, tout de suite
    private var fixe: Double? { fige ?? (reduceMotion || !Prefs.rewardAnim ? fin : nil) }

    var body: some View {
        GeometryReader { g in
            TimelineView(.animation(minimumInterval: 1 / 60, paused: fixe != nil)) { tl in
                let t = fixe ?? tl.date.timeIntervalSince(debut)
                ZStack {
                    Canvas { ctx, s in atelier.dessiner(event, ctx, s, t) }
                    textes(t, g.size)
                }
            }
            .onAppear { debut = Date() }
        }
        .background(event.newRank == nil ? T.bg : T.ink)
        .ignoresSafeArea()
        .overlay(alignment: .bottom) {
            Button("Continuer", action: onClose).buttonStyle(PrimaryButton(color: event.newRank == nil ? T.ink : T.accent))
                .padding(.horizontal, 22).padding(.bottom, 12).accessibilityIdentifier("niveau-continuer")
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityAddTraits(.isModal)
        .task { await vibrer() }
    }

    @ViewBuilder private func textes(_ t: Double, _ s: CGSize) -> some View {
        if let r = event.newRank {
            let k = t - Demolition.boum, m = Courbe.seg(t, Demolition.montee, Demolition.montee + 0.3), f = t - Demolition.montee - 0.25
            Text("Niveau").font(.title3.weight(.bold)).foregroundStyle(.white).opacity(Courbe.seg(k, 0.5, 0.9) * (1 - m))
                .position(x: s.width / 2, y: s.height * 0.13)
            // Le personnage du nouveau rang sort à la place du chiffre
            RankBadge(rank: Ranks.get(r), size: 170, live: f > 0)
                .scaleEffect(max(0.01, Courbe.ressort(f, 10, 5.5))).opacity(f > 0 ? 1 : 0)
                .position(x: s.width / 2, y: s.height * 0.475)
            VStack(spacing: 2) {
                Text(Ranks.get(r).name).font(.system(size: 42, weight: .heavy)).foregroundStyle(.white).accessibilityIdentifier("nouveau-rang")
                Text("Nouveau rang, nouvelle pose").font(.headline).foregroundStyle(.white.opacity(0.85))
            }
            .shadow(color: .black.opacity(0.6), radius: 8)
            .opacity(Courbe.seg(f, 0.2, 0.5)).position(x: s.width / 2, y: s.height * 0.64)
        } else {
            Text("Niveau").font(.title3.weight(.bold)).foregroundStyle(T.ink).opacity(Courbe.seg(t, 1.1, 1.5)).position(x: s.width / 2, y: s.height * 0.13)
            Text(suite).font(.headline).foregroundStyle(T.ink).multilineTextAlignment(.center).padding(.horizontal, 24)
                .opacity(Courbe.seg(t, 2.4, 2.8)).position(x: s.width / 2, y: s.height * 0.72)
        }
        // VoiceOver : le chiffre est un dessin
        Color.clear.frame(width: 1, height: 1).accessibilityElement().accessibilityLabel(Text("Niveau \(event.level)")).accessibilityIdentifier("nouveau-niveau")
    }

    private var suite: String {
        guard let r = Ranks.list.first(where: { $0.from > event.level }) else { return "" }
        let n = r.from - event.level
        return n == 1 ? String(localized: "Plus qu'un niveau avant le rang \(r.name)") : String(localized: "Encore \(n) niveaux avant le rang \(r.name)")
    }

    private func vibrer() async {
        guard event.newRank != nil else {
            SoundKit.shared.reward(levelUp: true)
            guard fixe == nil else { return Haptics.success() }
            try? await Task.sleep(for: .seconds(2.1))
            if !Task.isCancelled { Haptics.success() }
            return
        }
        guard fixe == nil else { SoundKit.shared.reward(levelUp: true, rank: true); return Haptics.success() }
        // Les fissures : des coups de plus en plus rapprochés, puis l'explosion
        var avant = 0.0
        for t in [0.5, 0.8, 1.02, 1.18, 1.3, 1.4, Demolition.boum] {
            try? await Task.sleep(for: .seconds(t - avant))
            guard !Task.isCancelled else { return }
            avant = t
            if t < Demolition.boum { Haptics.tap() } else { Haptics.cran(true); Haptics.success(); SoundKit.shared.reward(levelUp: true, rank: true) }
        }
        try? await Task.sleep(for: .seconds(Demolition.montee + 0.35 - avant))
        if !Task.isCancelled { Haptics.cran(true) }
    }
}
