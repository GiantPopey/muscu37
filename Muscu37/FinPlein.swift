import SwiftUI

/// Dernier écran du plein écran : où en est la séance, la terminer ou l'abandonner
struct FinPlein: View {
    @Environment(Store.self) private var store
    let a: Accueil
    /// Mini-barre du coach en bas
    let mini: Bool
    let aller: (Int) -> Void
    let terminer: () -> Void
    let abandonner: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(a.aEnregistrer ? L("Bravo") : L("Fin de séance")).font(T.display(42)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.7)
                TimelineView(.everyMinute) { tl in
                    let coupe = a.draft.coupures.reduce(0) { $0 + $1.duree }, debut = a.draft.startedAt ?? tl.date
                    Text("\(max(0, Int((tl.date.timeIntervalSince(debut) - coupe) / 60))) min · \(a.finies) étapes sur \(a.etapes.count)")
                        .font(.subheadline).foregroundStyle(T.sub)
                }
                VStack(spacing: 0) {
                    ForEach(a.etapes) { e in
                        Button { aller(e.id) } label: {
                            HStack(spacing: 12) {
                                NumeroEtape(e: e, prochaine: false)
                                Text(e.block.ex.map { P.name(store.actual($0, a.draft)) }.joined(separator: " · "))
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(e.finie ? T.sub : T.ink).lineLimit(2).minimumScaleFactor(0.8)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                BadgeSimple(e: e)
                            }
                            .frame(maxHeight: 48).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("fin-etape-\(e.id)")
                    }
                }
                .padding(.top, 14)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 62)
            Spacer(minLength: 8)
            if a.aEnregistrer {
                Button(action: terminer) { Label("Enregistrer", systemImage: "checkmark") }
                    .buttonStyle(PrimaryButton()).accessibilityIdentifier("enregistrer-finie")
            } else {
                Button("Terminer et enregistrer", action: terminer).buttonStyle(PrimaryButton(color: T.ink)).accessibilityIdentifier("terminer")
            }
            if a.ouverte {
                Button("Abandonner la séance", action: abandonner)
                    .font(.subheadline.weight(.semibold)).foregroundStyle(T.sub).frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityIdentifier("abandonner-seance")
            }
        }
        .padding(.horizontal, 22).padding(.top, 10)
        .padding(.bottom, mini ? 86 : 8)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}
