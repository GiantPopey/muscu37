import SwiftUI

/// Charge conseillée d'un exercice, touchée en plein écran : la raison, puis deux choix. Rien ne change sans réponse
struct ConseilSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let conseil: Advice
    let dayId: String
    let week: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(P.name(store.actual(conseil.ex, store.draft(dayId, week)))).font(.title3.weight(.heavy)).foregroundStyle(T.ink)
            Text(conseil.reason).font(.subheadline).foregroundStyle(T.sub)
            HStack(spacing: 14) {
                Text(nf(conseil.from) + " kg").font(.title2.weight(.heavy)).foregroundStyle(T.sub)
                Image(systemName: "arrow.right").font(.title3.weight(.heavy)).foregroundStyle(T.accent)
                Text(nf(conseil.to) + " kg").font(.largeTitle.weight(.heavy)).foregroundStyle(T.ink)
            }
            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity).padding(.vertical, 16)
            Button("Passer à \(nf(conseil.to)) kg") { choisir(conseil.to) }.buttonStyle(PrimaryButton()).accessibilityIdentifier("conseil-passer")
            Button("Garder \(nf(conseil.from)) kg") { choisir(conseil.from) }
                .font(.subheadline.weight(.bold)).foregroundStyle(T.sub).frame(maxWidth: .infinity, minHeight: 44).accessibilityIdentifier("conseil-garder")
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 20).padding(.top, 28)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(T.card)
    }

    /// La réponse est la charge du jour : le conseil disparaît, dans la liste comme en plein écran
    private func choisir(_ kg: Double) {
        Haptics.tap()
        store.charge(conseil.ex, conseil.fmt, dayId, week).wrappedValue = kg
        dismiss()
    }
}
