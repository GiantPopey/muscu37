import SwiftUI

// MARK: Charges à revoir

struct AdviceSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let dayId: String
    let week: String
    @State private var decided: [String: Bool] = [:]
    @State private var regles = false

    var body: some View {
        let advices = store.conseils(day: P.day(dayId), week: week)
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    Text("Rien ne change sans ton accord.").font(.callout).foregroundStyle(T.sub).frame(maxWidth: .infinity)
                    ForEach(advices) { a in card(a) }
                    explication
                }
                .padding(.horizontal, 20).padding(.vertical, 10)
            }
            .safeAreaInset(edge: .bottom) {
                Button("Terminé") {
                    var d = store.draft(dayId, week)
                    d.advised = true
                    store.setDraft(d, dayId, week)
                    dismiss()
                }
                .buttonStyle(PrimaryButton(color: T.ink)).padding(.horizontal, 20).padding(.vertical, 10)
            }
            .background(T.bg)
            .navigationTitle(advices.count == 1 ? L("1 charge à revoir") : String(localized: "\(advices.count) charges à revoir"))
            .navigationBarTitleDisplayMode(.inline)
            .croix { dismiss() }
            .retourGlisse()
        }
    }

    private var explication: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { withAnimation(.snappy) { regles.toggle() } } label: {
                HStack {
                    Text("Comment l'app décide").font(.callout.weight(.medium)).foregroundStyle(T.ink)
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(hex: 0xB4B4B9)).rotationEffect(.degrees(regles ? 90 : 0))
                }
                .frame(minHeight: 56).contentShape(Rectangle())
            }
            .buttonStyle(Nu())
            if regles {
                Text("Monter : tout réussi et « facile » 3 séances de suite, au moins 2 semaines à cette charge, ou « trop facile » une fois.\nBaisser : « très difficile » ou séries ratées 2 fois de suite.\nSinon, on garde : le corps continue de s'adapter.")
                    .font(.footnote).foregroundStyle(T.sub).padding(.bottom, 16)
            }
        }
        .padding(.horizontal, 18).card()
    }

    private func card(_ a: Advice) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 16) {
                Group {
                    if ExerciseAnimation.available(a.ex) { ExerciseAnimation(ex: a.ex) } else { Image(systemName: P.icon(a.ex)).font(.title).foregroundStyle(T.accent) }
                }
                .frame(width: 62, height: 60).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(P.name(a.ex)).font(.headline).foregroundStyle(T.ink)
                    Text(a.reason).font(.footnote).foregroundStyle(T.sub)
                    (Text(nf(a.from) + " kg → ").foregroundColor(T.sub) + Text(nf(a.to) + " kg").fontWeight(.heavy).foregroundColor(T.ink))
                        .font(.title2).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7).padding(.top, 3)
                }
            }
            if let d = decided[a.key] {
                Text(d ? L("Charge changée pour aujourd'hui") : L("Charge gardée")).font(.subheadline.bold()).foregroundStyle(T.ok)
            } else {
                HStack(spacing: 10) {
                    Button("Garder \(nf(a.from))") { decided[a.key] = false }
                        .buttonStyle(SecondaryButton())
                    Button("Passer à \(nf(a.to))") {
                        var d = store.draft(dayId, week)
                        d.kg[a.key] = a.to
                        store.setDraft(d, dayId, week)
                        decided[a.key] = true
                    }
                    .buttonStyle(PrimaryButton())
                }
            }
        }
        .padding(14).card()
    }
}
