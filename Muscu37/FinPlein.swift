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
                    // À gauche du choix plein écran ou liste
                    .padding(.trailing, 36)
                TimelineView(.everyMinute) { tl in
                    let coupe = a.draft.coupures.reduce(0) { $0 + $1.duree }, debut = a.draft.startedAt ?? tl.date
                    let min = max(0, Int((tl.date.timeIntervalSince(debut) - coupe) / 60))
                    (a.finies == 1 ? Text("\(min) min · 1 étape sur \(a.etapes.count)") : Text("\(min) min · \(a.finies) étapes sur \(a.etapes.count)"))
                        .font(.subheadline).foregroundStyle(T.sub)
                }
                VStack(spacing: 0) {
                    ForEach(a.etapes) { e in
                        Button { aller(e.id) } label: {
                            HStack(spacing: 12) {
                                NumeroEtape(e: e, prochaine: false)
                                VStack(alignment: .leading, spacing: 2) {
                                    ForEach(e.block.ex, id: \.self) { x in
                                        Text(P.name(store.actual(x, a.draft), fmt: e.fmt)).lineLimit(1).minimumScaleFactor(0.75)
                                    }
                                }
                                .font(.subheadline.weight(.semibold)).foregroundStyle(e.finie ? T.sub : T.ink)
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
