import SwiftUI

/// Charge conseillée d'un exercice, touchée en plein écran : la raison, puis deux choix. Rien ne change sans réponse
struct ConseilSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let conseil: Advice
    let dayId: String
    let week: String
    var body: some View {
        let real = store.actual(conseil.ex, store.draft(dayId, week))
        ScrollView {
            VStack(spacing: 14) {
                HStack(alignment: .top, spacing: 16) {
                    Group {
                        if ExerciseAnimation.available(real) { ExerciseAnimation(ex: real) } else { Image(systemName: P.icon(real)).font(.largeTitle).foregroundStyle(T.accent) }
                    }
                    .frame(width: 96, height: 84).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(P.name(real)).font(.title3.weight(.heavy)).foregroundStyle(T.ink)
                        Text(conseil.reason).font(.subheadline).foregroundStyle(T.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                (Text(nf(conseil.from) + " kg → ").foregroundColor(T.sub) + Text(nf(conseil.to) + " kg").fontWeight(.heavy).foregroundColor(T.ink))
                    .font(.largeTitle).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 20).padding(.top, 32)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                Button("Passer à \(nf(conseil.to)) kg") { choisir(conseil.to) }.buttonStyle(PrimaryButton()).accessibilityIdentifier("conseil-passer")
                Button("Garder \(nf(conseil.from)) kg") { choisir(conseil.from) }.buttonStyle(SecondaryButton()).accessibilityIdentifier("conseil-garder")
            }
            .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 8).background(T.bg)
        }
        .background(T.bg)
        .retourGlisse()
    }

    /// La réponse est la charge du jour : le conseil disparaît, dans la liste comme en plein écran
    private func choisir(_ kg: Double) {
        Haptics.tap()
        store.charge(conseil.ex, conseil.fmt, dayId, week).wrappedValue = kg
        dismiss()
    }
}
