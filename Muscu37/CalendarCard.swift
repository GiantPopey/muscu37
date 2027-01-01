import SwiftUI

/// Calendrier des séances : jour, semaine, mois, année (les vues sont dans CalendrierVues.swift)
struct CalendarCard: View {
    @Environment(Store.self) var store
    @Environment(UIState.self) var ui
    @Binding var view: Int
    /// Date affichée : flèches, balayage, ou un jour choisi dans la liste des mois
    @Binding var anchor: Date
    @State var toDelete: LogItem?
    @State var editLog: LogItem?
    @State private var scroller = false
    var cal: Calendar { Self.cal }
    private static var cal: Calendar {
        var c = Calendar(identifier: .iso8601)
        c.locale = .current
        c.timeZone = .current
        return c
    }

    var body: some View {
        // Deux séances le même jour : les deux, dans l'ordre
        let parJour = Dictionary(grouping: store.data.logs.sorted { $0.id < $1.id }, by: \.date)
        VStack(spacing: 12) {
            Picker("Vue", selection: $view) {
                Text("Jour").tag(0)
                Text("Semaine").tag(1)
                Text("Mois").tag(2)
                Text("Année").tag(3)
            }
            .pickerStyle(.segmented)
            VStack(spacing: 10) {
                navBar(parJour)
                switch view {
                case 0: jour(parJour[D.string(anchor)] ?? [])
                case 1: semaine(parJour)
                case 3: annee()
                default: mois(parJour)
                }
            }
            .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 12)
            .frame(maxWidth: .infinity, minHeight: 290, alignment: .top)
            .card()
            .contentShape(Rectangle())
            // Balayer : période suivante ou précédente ; le défilement de la page garde la main en hauteur
            .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { g in
                let t = g.translation
                if abs(t.width) > 60, abs(t.width) > 2 * abs(t.height) { move(t.width < 0 ? 1 : -1) }
            })
        }
        .deleteLogConfirmation($toDelete, store: store)
        .sheet(item: $editLog) { l in LogEditor(log: l).environment(store) }
        .fullScreenCover(isPresented: $scroller) {
            MonthScroller(anchor: anchor, aujourdhui: revenir) { d in ouvrir(d) }.environment(store)
        }
    }

    private static let unites: [Calendar.Component] = [.day, .weekOfYear, .month, .year]
    /// Date affichée après `n` périodes (vue : 0 jour, 1 semaine, 2 mois, 3 année)
    static func deplacer(_ d: Date, vue: Int, _ n: Int) -> Date { cal.date(byAdding: unites[vue], value: n, to: d) ?? d }
    /// Période en cours : pas de lien « Revenir à aujourd'hui »
    static func actuelle(_ d: Date, vue: Int, now: Date = Date()) -> Bool { cal.isDate(d, equalTo: now, toGranularity: unites[vue]) }

    private func move(_ n: Int) {
        Haptics.tap()
        withAnimation(.snappy) { anchor = Self.deplacer(anchor, vue: view, n) }
    }
    private func revenir() { withAnimation(.snappy) { anchor = store.maintenant() } }
    /// Toucher un jour : son détail
    func ouvrir(_ d: Date) {
        Haptics.tap()
        withAnimation(.snappy) { anchor = d; view = 0 }
    }

    /// ‹ période précédente · titre (toucher : tous les mois) · période suivante ›
    private func navBar(_ parJour: [String: [LogItem]]) -> some View {
        HStack(spacing: 0) {
            fleche("chevron.left", L("Période précédente"), "cal-prec") { move(-1) }
            VStack(spacing: 2) {
                Button { scroller = true } label: {
                    HStack(spacing: 6) {
                        Text(title).font(.title3.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.6)
                        Image(systemName: "calendar").font(.callout)
                    }
                    .frame(maxWidth: .infinity, minHeight: 28).contentShape(Rectangle())
                }
                .accessibilityHint("Ouvre tous les mois").accessibilityIdentifier("cal-date")
                sousTitre(parJour)
                // Hors de la période actuelle : un lien discret pour y revenir
                if !Self.actuelle(anchor, vue: view, now: store.maintenant()) {
                    Button(action: revenir) {
                        Label("Revenir à aujourd'hui", systemImage: "arrow.uturn.backward").font(.footnote.weight(.semibold))
                            .frame(minHeight: 24).contentShape(Rectangle().inset(by: -8))
                    }
                    .accessibilityIdentifier("cal-aujourdhui")
                }
            }
            fleche("chevron.right", L("Période suivante"), "cal-suiv") { move(1) }
        }
        .buttonStyle(.plain)
        .foregroundStyle(T.ink)
    }

    private func fleche(_ icone: String, _ nom: String, _ id: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icone).font(.headline.weight(.semibold)).frame(width: 40, height: 44).contentShape(Rectangle()) }
            .accessibilityLabel(nom).accessibilityIdentifier(id)
    }

    private var title: String {
        let now = store.maintenant()
        switch view {
        case 0: return JourTexte.long(anchor) + (cal.isDate(anchor, equalTo: now, toGranularity: .year) ? "" : " \(cal.component(.year, from: anchor))")
        case 1:
            let a = cal.dateInterval(of: .weekOfYear, for: anchor)?.start ?? anchor, b = cal.date(byAdding: .day, value: 6, to: a) ?? anchor
            return (a..<b).formatted(.interval.day().month(.wide))
        case 3: return String(cal.component(.year, from: anchor))
        default: return JourTexte.mois(anchor, now)
        }
    }

    /// Légende du mois, nombre de séances de la semaine ou de l'année
    @ViewBuilder private func sousTitre(_ parJour: [String: [LogItem]]) -> some View {
        switch view {
        case 1: nombre(joursDeLaSemaine.reduce(0) { $0 + (parJour[D.string($1)]?.count ?? 0) })
        case 2: HStack(spacing: 14) { legende(T.accent, L("Haut")); legende(T.ink, L("Bas")) }
        case 3: nombre(store.data.logs.filter { $0.date.hasPrefix(String(format: "%04d-", cal.component(.year, from: anchor))) }.count)
        default: EmptyView()
        }
    }

    func nombre(_ n: Int) -> some View {
        Text(n > 1 ? String(localized: "\(n) séances") : n == 1 ? L("1 séance") : L("0 séance")).font(.subheadline).foregroundStyle(T.sub)
    }
    func legende(_ c: Color, _ t: String, contour: Bool = false) -> some View {
        HStack(spacing: 5) {
            Group { if contour { Circle().strokeBorder(c, lineWidth: 1.5) } else { Circle().fill(c) } }.frame(width: 9, height: 9)
            Text(t).font(.subheadline).foregroundStyle(T.sub)
        }
    }

    var joursDeLaSemaine: [Date] {
        let start = cal.dateInterval(of: .weekOfYear, for: anchor)?.start ?? anchor
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    /// Appui long sur une séance, dans le mois ou la semaine
    @ViewBuilder func menu(_ logs: [LogItem]) -> some View {
        ForEach(logs) { l in
            Section(P.day(l.day).titleL) {
                Button { editLog = l } label: { Label("Modifier la séance", systemImage: "square.and.pencil") }
                Button(role: .destructive) { toDelete = l } label: { Label("Supprimer la séance", systemImage: "trash") }
            }
        }
    }
}
