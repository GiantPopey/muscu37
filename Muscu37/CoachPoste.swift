import SwiftUI

extension CoachEngine {
    /// Superset : les secondes pour aller à l'autre machine (en pause, la page de repos revient avec ses boutons)
    var changeDePoste: Bool { isRest && !free && !isPaused && step?.isSegment != true && step?.label == L("Change de poste") }
}

/// Surface d'un liquide : deux sinus qui glissent l'un contre l'autre
struct Vague: Shape {
    /// Hauteur de la surface, depuis le haut
    var niveau: CGFloat
    var t: Double
    var longueur = 1.1
    var vitesse = 2.1
    var ampleur: CGFloat = 9
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        for x in stride(from: r.minX, through: r.maxX + 6, by: 6) {
            let u = Double(x / max(r.width, 1)) * 2 * .pi
            let y = sin(u * longueur + t * vitesse) + 0.45 * sin(u * longueur * 1.9 - t * vitesse * 1.4)
            p.addLine(to: CGPoint(x: x, y: niveau + ampleur * CGFloat(y)))
        }
        p.addLine(to: CGPoint(x: r.maxX + 6, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// « Change de poste » : tout l'écran se vide comme un liquide pendant le décompte ; le toucher n'importe où le coupe et lance la série
struct ChangeDePosteView: View {
    @State private var engine = CoachEngine.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let suivant: Step
    let charge: Double?
    /// Le liquide couvre encore l'en-tête du coach : son texte passe en blanc
    static func plein(_ e: CoachEngine, _ now: Date) -> Bool { !ExerciseAnimation.figee && e.remaining(now) / max(e.restTotal, 1) > 0.9 }

    var body: some View {
        Button { Haptics.tap(); engine.advance() } label: {
            GeometryReader { g in
                TimelineView(.animation(minimumInterval: 1 / 30, paused: ExerciseAnimation.figee)) { tl in
                    let fige = ExerciseAnimation.figee
                    let reste = fige ? 14 : engine.remaining(tl.date), part = fige ? 0.47 : min(1, max(0, reste / max(engine.restTotal, 1)))
                    let t = fige || reduceMotion ? 0 : tl.date.timeIntervalSinceReferenceDate
                    // Pleine, la surface est juste au-dessus de l'écran ; vide, juste en dessous
                    let niveau = (g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom) * (1 - part) - 16 * part + 16 * (1 - part), n = "\(max(0, Int(reste.rounded(.up))))"
                    let liquide = Vague(niveau: niveau, t: t, ampleur: reduceMotion ? 0 : 9)
                    ZStack {
                        T.bg
                        Vague(niveau: niveau - 9, t: t, longueur: 0.85, vitesse: -1.7, ampleur: reduceMotion ? 0 : 9).fill(Color(hex: 0xF0A3B3))
                        textes(n, g, T.ink, T.sub)
                        liquide.fill(T.accent)
                        // Les mêmes textes en blanc, là où il y a du liquide
                        textes(n, g, .white, .white.opacity(0.9)).mask(liquide).accessibilityHidden(true)
                        carte.frame(maxHeight: .infinity, alignment: .bottom).padding(.horizontal, 16).padding(.bottom, g.safeAreaInsets.bottom + 62)
                    }
                }
                .ignoresSafeArea()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("passer")
    }

    private func textes(_ n: String, _ g: GeometryProxy, _ c: Color, _ c2: Color) -> some View {
        VStack(spacing: 0) {
            Text("Change de poste").font(.title2.weight(.heavy)).foregroundStyle(c)
            Text(n).font(.system(size: min(230, g.size.height * 0.27), weight: .heavy)).monospacedDigit().foregroundStyle(c)
                .lineLimit(1).fixedSize().accessibilityIdentifier("chrono")
            Text("secondes").font(.headline).foregroundStyle(c2)
            Spacer(minLength: 0)
            Text("Touche l'écran si tu es déjà prêt").font(.subheadline).foregroundStyle(c2)
        }
        .frame(maxWidth: .infinity)
        // Sous l'en-tête du coach
        .padding(.top, g.safeAreaInsets.top + 64).padding(.bottom, g.safeAreaInsets.bottom + 22)
    }

    /// Où aller et quoi préparer
    private var carte: some View {
        HStack(spacing: 4) {
            if ExerciseAnimation.available(suivant.ex) { ExerciseAnimation(ex: suivant.ex).frame(width: 150, height: 165) }
            VStack(alignment: .leading, spacing: 3) {
                Text("Ensuite").font(.footnote.weight(.bold)).foregroundStyle(T.accent)
                Text(P.name(suivant.ex)).font(.title3.weight(.heavy)).foregroundStyle(T.ink).multilineTextAlignment(.leading).lineLimit(3).minimumScaleFactor(0.7)
                HStack(spacing: 8) {
                    if let charge, charge > 0 {
                        Text(nf(charge) + " kg").font(.headline.weight(.heavy).monospacedDigit()).foregroundStyle(T.ink).fixedSize()
                            .padding(.horizontal, 13).frame(height: 36).background(Capsule().fill(T.bg))
                    }
                    Text(suivant.reps.map { String(localized: "\($0) rép.") } ?? suivant.court ?? suivant.label).font(.subheadline.weight(.semibold)).foregroundStyle(T.sub)
                        .lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.leading)
                }
                .padding(.top, 8)
                if let c = suivant.cote { CotePastille(cote: c, taille: 13).padding(.top, 4) }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(T.card))
    }
}
