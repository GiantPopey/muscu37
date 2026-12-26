import SwiftUI

// MARK: Charges à revoir

struct AdviceSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let dayId: String
    let week: String
    @State private var decided: [String: Bool] = [:]

    var body: some View {
        let day = P.day(dayId)
        let advices = store.conseils(day: day, week: week)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("\(day.titleL) · avant de commencer").sectionLabel()
                    Text("\(advices.count) charge\(advices.count > 1 ? "s" : "") à revoir").font(.title.weight(.heavy))
                    Text("Rien ne change sans ton accord.").font(.subheadline).foregroundStyle(T.sub)
                    ForEach(advices) { a in card(a) }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Comment l'app décide").sectionLabel()
                        Text("Monter : tout réussi et « facile » 3 séances de suite, au moins 2 semaines à cette charge, ou « trop facile » une fois.\nBaisser : « très difficile » ou séries ratées 2 fois de suite.\nSinon, on garde : le corps continue de s'adapter.")
                            .font(.footnote).foregroundStyle(T.sub)
                    }
                    .padding(.top, 6)
                }
                .padding(16)
            }
            .background(T.bg)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Terminé") {
                        var d = store.draft(dayId, week)
                        d.advised = true
                        store.setDraft(d, dayId, week)
                        dismiss()
                    }
                }
            }
        }
    }

    private func card(_ a: Advice) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: P.icon(a.ex)).foregroundStyle(T.accent)
                Text(P.name(a.ex)).font(.headline)
                Spacer()
                Text("\(nf(a.from)) → \(nf(a.to)) kg").font(T.display(22)).foregroundStyle(a.to > a.from ? T.ok : T.accent)
            }
            Text(a.reason).font(.subheadline).foregroundStyle(T.sub)
            HStack(spacing: 6) {
                ForEach(Array(a.feels.enumerated()), id: \.offset) { _, f in
                    if let f {
                        Text(T.feelLabels[f]).font(.caption2.weight(.bold))
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill(T.feelColors[f].opacity(0.15)))
                            .foregroundStyle(T.feelColors[f])
                    }
                }
            }
            if let d = decided[a.key] {
                Text(d ? L("Charge changée pour aujourd'hui") : L("Charge gardée")).font(.subheadline.bold()).foregroundStyle(T.ok)
            } else {
                HStack(spacing: 8) {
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
        .padding(16).card()
    }
}
