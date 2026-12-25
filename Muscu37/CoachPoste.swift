import SwiftUI

extension CoachEngine {
    /// Superset : les secondes pour aller à l'autre machine (en pause, la page de repos revient avec ses boutons)
    var changeDePoste: Bool { isRest && !free && !isPaused && step?.isSegment != true && step?.label == L("Change de poste") }
}

/// « Change de poste » : décompte sur tout l'écran ; le toucher n'importe où le coupe et lance la série
struct ChangeDePosteView: View {
    @State private var engine = CoachEngine.shared
    let suivant: Step
    let charge: Double?
    var body: some View {
        Button { Haptics.tap(); engine.advance() } label: {
            VStack(spacing: 6) {
                Spacer(minLength: 0)
                Text("Change de poste").font(T.display(34)).textCase(.uppercase).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.6)
                TimelineView(.periodic(from: .now, by: 0.1)) { tl in
                    let reste = Int(engine.remaining(tl.date).rounded(.up))
                    Text("\(max(0, reste))").font(T.display(190)).monospacedDigit().foregroundStyle(reste <= 5 ? T.accent : T.ink)
                        .lineLimit(1).fixedSize().accessibilityIdentifier("chrono")
                }
                if ExerciseAnimation.available(suivant.ex) { ExerciseAnimation(ex: suivant.ex).frame(maxHeight: 190) }
                Text(P.name(suivant.ex)).font(.title2.weight(.heavy)).foregroundStyle(T.ink).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
                HStack(spacing: 6) {
                    if let charge, charge > 0 { Text(nf(charge) + " kg").foregroundStyle(T.accent); Text("·") }
                    Text(suivant.court ?? suivant.label)
                    if let c = suivant.cote { CotePastille(cote: c, taille: 14) }
                }
                .font(.headline.monospacedDigit()).foregroundStyle(T.sub)
                Spacer(minLength: 0)
                Text("Touche l'écran pour partir tout de suite.").font(.subheadline).foregroundStyle(T.sub)
            }
            .padding(.horizontal, 24).padding(.vertical, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("passer")
    }
}
