import SwiftUI

/// « Machine prise ? » : les autres étapes à faire ; celle-ci reste pour plus tard
struct MachinePrise: View {
    @Environment(Store.self) private var store
    let day: Day
    let week: String
    let autres: [Int]
    let choisir: (Int) -> Void
    let accueil: () -> Void

    static func noms(_ b: Block, _ d: Draft) -> [String] { b.ex.map { P.name(Store.shared.actual($0, d), fmt: b.fractionne ? "cardioF" : "cardio") } }

    var body: some View {
        let blocks = day.blocks(week), d = store.draft(day.id, week)
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                Text("Machine prise ?").font(.title.weight(.heavy)).foregroundStyle(T.ink)
                Text(autres.isEmpty ? "C'est la dernière étape à faire." : "Choisis une autre étape. Celle-ci reste pour plus tard.")
                    .font(.subheadline).foregroundStyle(T.sub).fixedSize(horizontal: false, vertical: true)
                if !autres.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(autres, id: \.self) { i in
                            if i != autres.first { Rectangle().fill(T.line).frame(height: 1) }
                            ligne(i, blocks[i], d)
                        }
                    }
                    .padding(.horizontal, 14).card().padding(.top, 14)
                }
            }
            .padding(.horizontal, 20).padding(.top, 30)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            Button("Revenir à l'accueil", action: accueil).buttonStyle(SecondaryButton())
                .padding(.horizontal, 20).padding(.vertical, 12).background(T.bg).accessibilityIdentifier("autre-accueil")
        }
        .background(T.bg)
        .presentationDetents(autres.count > 5 ? [.large] : [.height(250 + 64 * CGFloat(autres.count)), .large])
        .presentationDragIndicator(.visible)
    }

    private func ligne(_ i: Int, _ b: Block, _ d: Draft) -> some View {
        let noms = Self.noms(b, d)
        return Button { Haptics.tap(); choisir(i) } label: {
            HStack(spacing: 12) {
                RondEtat(etat: .aFaire(i + 1))
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(noms, id: \.self) { Text($0).font(.subheadline.weight(.semibold)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.8) }
                    if b.kind == .cardio { Text(P.subtitle(b, fmt: "cardio")).font(.subheadline).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.8) }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(hex: 0xB4B4B9))
            }
            .padding(.vertical, 9).frame(minHeight: 60).contentShape(Rectangle())
        }
        .buttonStyle(Nu())
        .accessibilityLabel(Text("Étape \(i + 1)") + Text(verbatim: ", " + noms.joined(separator: ", ")))
        .accessibilityIdentifier("autre-etape-\(i)")
    }
}
