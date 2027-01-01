import SwiftUI

/// Calendrier plein écran qui défile de haut en bas, mois après mois, comme l'app Calendrier.
/// Toucher un jour l'ouvre dans la vue Jour.
struct MonthScroller: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let anchor: Date
    /// Revenir à aujourd'hui, dans la vue en cours
    let aujourdhui: () -> Void
    let onPick: (Date) -> Void

    private var cal: Calendar { Series.calendrier }

    /// Du premier mois avec des données (au moins un an avant) jusqu'à un an après aujourd'hui
    private var months: [Date] {
        let first = ([D.string(store.maintenant()), D.string(anchor)] + store.data.logs.map(\.date) + store.data.absences.map(\.start)).min() ?? D.string(store.maintenant())
        let now = store.maintenant()
        guard let from = cal.date(byAdding: .month, value: -12, to: D.date(first)).flatMap({ cal.dateInterval(of: .month, for: $0)?.start }),
              let to = cal.date(byAdding: .month, value: 12, to: max(now, anchor)) else { return [] }
        var out: [Date] = [], m = from
        while m <= to, out.count < 600 {
            out.append(m)
            m = cal.date(byAdding: .month, value: 1, to: m) ?? to.addingTimeInterval(1)
        }
        return out
    }

    private func key(_ d: Date) -> String { String(D.string(cal.dateInterval(of: .month, for: d)?.start ?? d).prefix(7)) }

    var body: some View {
        let parJour = Dictionary(store.data.logs.map { ($0.date, $0) }, uniquingKeysWith: { ($0.start ?? .distantPast, $0.id) > ($1.start ?? .distantPast, $1.id) ? $0 : $1 })
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        ForEach(months, id: \.self) { m in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(JourTexte.majuscule(m.formatted(.dateTime.month(.wide).year()))).font(.title3.weight(.heavy)).foregroundStyle(T.ink).padding(.leading, 4)
                                GrilleMois(mois: m, lettres: false) { d in cell(d, parJour[D.string(d)]) }
                            }
                            .id(key(m))
                        }
                    }
                    .padding(.horizontal, 20).padding(.vertical, 12)
                }
                .onAppear { proxy.scrollTo(key(anchor), anchor: .top) }
            }
            .safeAreaInset(edge: .top, spacing: 0) { LettresDesJours().padding(.horizontal, 20).padding(.vertical, 6).background(T.bg) }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button { aujourdhui(); dismiss() } label: { Text("Revenir à aujourd'hui").padding(.horizontal, 30) }
                    .buttonStyle(PrimaryButton(color: T.ink)).fixedSize(horizontal: true, vertical: false)
                    .padding(.top, 24).padding(.bottom, 12).frame(maxWidth: .infinity)
                    .background(LinearGradient(colors: [T.bg.opacity(0), T.bg], startPoint: .top, endPoint: .center).ignoresSafeArea())
                    .accessibilityIdentifier("mois-aujourdhui")
            }
            .background(T.bg)
            .navigationTitle("Tous les mois").navigationBarTitleDisplayMode(.inline)
            .croix { dismiss() }
            .retourGlisse()
        }
    }

    private func cell(_ d: Date, _ log: LogItem?) -> some View {
        CaseJour(date: d, log: log, absent: store.absence(on: d) != nil, aujourdhui: cal.isDate(d, inSameDayAs: store.maintenant()))
            .modifier(Touche(id: "tous-" + D.string(d)) { onPick(d); dismiss() })
    }
}
