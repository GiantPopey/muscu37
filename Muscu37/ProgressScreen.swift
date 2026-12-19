import SwiftUI
import Charts

struct ChartPoint: Identifiable {
    let id = UUID()
    let date: Date
    let kg: Double
}

struct ProgressScreen: View {
    @Environment(UIState.self) private var ui
    @Environment(Store.self) private var store
    @State private var wDate = Date()
    @State private var wKg: Double?
    @State private var exKey = ""
    /// Vélo : ce que montre la courbe (calories, résistance, durée ou distance)
    @State private var cardioMetric = "kcal"
    @State private var importText = ""
    @State private var importMsg = ""
    @State private var nutrition: Sante.Nutrition?
    /// Calendrier : vue (0 jour … 3 année) et date affichée ; les apports de Santé suivent le jour affiché en vue Jour
    @State private var calView = 2
    @State private var calAnchor = Date()
    private var jourApports: Date { calView == 0 ? calAnchor : Date() }
    private var apportsDuJour: Bool { Calendar.current.isDateInToday(jourApports) }
    @State private var toDelete: LogItem?
    @State private var editLog: LogItem?
    @State private var exportSheet = false

    var body: some View {
        NavigationStack {
            List {
                Section { CalendarCard(view: $calView, anchor: $calAnchor) }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                if Sante.enabled { nutritionSection }
                CardioSection()
                VolumeSection()
                weightSection
                weighInSection
                recentWeightsSection
                loadSection
                historySection
                backupSection
            }
            .pageHeader(title: "Progrès")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { hideKeyboard() }
                }
            }
            .task {
                guard Sante.enabled else { return }
                await Sante.shared.syncWeights(into: store)
            }
            .task(id: D.string(jourApports)) {
                guard Sante.enabled else { return }
                nutrition = await Sante.shared.nutrition(on: jourApports)
            }
            .deleteLogConfirmation($toDelete, store: store)
            .sheet(item: $editLog) { l in LogEditor(log: l).environment(store) }
            .profileSheet(tab: 2, ui: ui, store: store)
            .onAppear {
                if exKey.isEmpty || !store.exerciseKeys.contains(exKey) { exKey = store.exerciseKeys.first ?? "" }
            }
        }
    }

    private var weightSection: some View {
        let wk = store.weekly()
        return Section {
            if let l = wk.last {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(nf(l.kg)) kg").font(.largeTitle.bold())
                    if wk.count > 1 {
                        Text(delta(l.kg - wk[wk.count - 2].kg) + L(" kg vs semaine précédente"))
                            .font(.subheadline).foregroundColor(.secondary)
                    }
                }
                Chart(wk) { p in
                    LineMark(x: .value(L("Semaine"), p.date), y: .value("kg", p.kg))
                        .interpolationMethod(.monotone)
                    PointMark(x: .value(L("Semaine"), p.date), y: .value("kg", p.kg))
                }
                .chartYScale(domain: yDomain(wk.map(\.kg)))
                .frame(height: 200)
            } else {
                Text("Pas encore de pesée.").foregroundColor(.secondary)
            }
        } header: {
            Text("Poids de corps · moyenne par semaine")
        }
    }

    private var nutritionSection: some View {
        Section {
            if let n = nutrition, !n.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(Int(n.kcal.rounded())) kcal").font(.largeTitle.bold()).monospacedDigit()
                }
                HStack {
                    macro(L("Protéines"), n.protein)
                    macro(L("Glucides"), n.carbs)
                    macro(L("Lipides"), n.fat)
                }
            } else {
                Text(apportsDuJour ? L("Aucun repas enregistré dans Santé aujourd'hui.") : L("Aucun repas enregistré dans Santé ce jour-là."))
                    .foregroundColor(.secondary)
            }
        } header: {
            Text("Apports du jour · Santé")
        } footer: {
            Text("Repris de Santé (ex. CalAI, si son partage vers Santé est activé).")
        }
    }

    private func macro(_ label: String, _ g: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(Int(g.rounded())) g").font(.headline).monospacedDigit()
            Text(label).font(.caption).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var weighInSection: some View {
        Section {
            DatePicker("Date", selection: $wDate, in: ...Date(), displayedComponents: .date)
            HStack {
                TextField("Poids en kg", value: $wKg, format: .number.precision(.fractionLength(0...1)))
                    .keyboardType(.decimalPad)
                    .monospacedDigit()
                Button("Ajouter") {
                    if let v = wKg, v > 20, v < 300 {
                        store.addWeight(v, on: wDate)
                        wKg = nil
                        hideKeyboard()
                        Haptics.tap()
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(wKg == nil)
            }
        } header: {
            Text("Nouvelle pesée")
        } footer: {
            Text("Pèse-toi 3 à 4 matins par semaine, à jeun.")
        }
    }

    private var recentWeightsSection: some View {
        let recent = store.data.weights.sorted { $0.date > $1.date }.prefix(8)
        return Section {
            ForEach(Array(recent)) { w in
                HStack {
                    Text(D.label(w.date))
                    Spacer()
                    if w.source == "sante" {
                        Image(systemName: "heart.fill").font(.caption).foregroundColor(.pink)
                            .accessibilityLabel("Importée de Santé")
                    }
                    Text("\(nf(w.kg)) kg").monospacedDigit().foregroundColor(.secondary)
                }
                .swipeActions {
                    Button("Supprimer", role: .destructive) { store.deleteWeight(w.id) }
                }
            }
        } header: {
            Text("Dernières pesées")
        } footer: {
            Text("Glisse une pesée vers la gauche pour la supprimer.")
        }
    }

    private var loadSection: some View {
        let keys = store.exerciseKeys
        let parts = exKey.split(separator: "|").map(String.init)
        let cardio = parts.count == 2 && parts[1].hasPrefix("cardio")
        // Vélo : pas de charge, on suit la valeur choisie (séances sans cette valeur notée : absentes de la courbe)
        let value = { (e: Entry, l: LogItem) -> Double? in
            guard cardio else { return e.kg }
            switch cardioMetric {
            case "resist": return e.resist?.first.flatMap { $0 > 0 ? Double($0) : nil }
            case "mins": return Double(e.mins ?? Int(Series.planned(e, in: l)))
            case "km": return e.km
            default: return e.kcal.map(Double.init)
            }
        }
        let unit = cardio ? ["resist": L("niv."), "mins": "min", "km": "km"][cardioMetric] ?? "kcal" : "kg"
        let pts: [ChartPoint] = parts.count == 2
            ? store.data.logs.flatMap { l in
                l.entries.filter { $0.ex == parts[0] && $0.fmt == parts[1] && $0.result != "skip" }.compactMap { e in value(e, l).map { ChartPoint(date: D.date(l.date), kg: $0) } }
            }.sorted { $0.date < $1.date }
            : []
        return Section("Charges") {
            if keys.isEmpty {
                Text("Enregistre une séance pour voir tes courbes.").foregroundColor(.secondary)
            } else {
                Picker("Exercice", selection: $exKey) {
                    ForEach(keys, id: \.self) { k in Text(keyLabel(k)).tag(k) }
                }
                if cardio {
                    Picker("Suivre", selection: $cardioMetric) {
                        Text("Calories").tag("kcal"); Text("Résistance").tag("resist"); Text("Durée").tag("mins"); Text("Distance").tag("km")
                    }
                    .pickerStyle(.segmented)
                }
                if pts.isEmpty && cardio {
                    Text("Note cette valeur en fin de vélo pour voir ta progression.").foregroundColor(.secondary)
                }
                if let f = pts.first, let l = pts.last {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(nf(l.kg)) \(unit)").font(.largeTitle.bold())
                        Text(String(localized: "départ \(nf(f.kg)) \(unit)") + (pts.count > 1 ? ", " + delta(l.kg - f.kg) + " " + unit : ""))
                            .font(.subheadline).foregroundColor(.secondary)
                    }
                    Chart(pts) { p in
                        LineMark(x: .value(L("Date"), p.date), y: .value("kg", p.kg))
                        PointMark(x: .value(L("Date"), p.date), y: .value("kg", p.kg))
                    }
                    .chartYScale(domain: yDomain(pts.map(\.kg)))
                    .frame(height: 200)
                }
            }
        }
    }

    private var historySection: some View {
        Section {
            if store.data.logs.isEmpty {
                Text("Aucune séance pour l'instant.").foregroundColor(.secondary)
            }
            ForEach(store.sortedLogs) { l in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(D.label(l.date)) · \(P.day(l.day).titleL) · sem. \(l.week)")
                    Text("\(l.entries.filter { $0.result != "skip" }.count) exercices faits · \(l.entries.filter { $0.result == "ok" }.count) réussis").font(.caption).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                // Toucher une séance : la modifier
                .onTapGesture { editLog = l }
                // Glisser à gauche, puis confirmer (séance enregistrée par erreur)
                .swipeActions {
                    Button("Supprimer", role: .destructive) { toDelete = l }
                }
            }
        } header: {
            Text("Séances enregistrées")
        }
    }

    private var backupSection: some View {
        Section {
            Button { exportSheet = true } label: { Label("Exporter mes données…", systemImage: "square.and.arrow.up") }
                .sheet(isPresented: $exportSheet) { ExportSheet().environment(store) }
        } footer: {
            Text("Importer et réinitialiser : Profil › Mes données.")
        }
    }

    private func keyLabel(_ k: String) -> String {
        let p = k.split(separator: "|").map(String.init)
        guard p.count == 2 else { return k }
        return P.name(p[0]) + " · " + P.fmtLabel(p[1])
    }

    /// Échelle lisible même avec un seul point : au moins 2 kg d'amplitude, marge de 10 %.
    private func yDomain(_ v: [Double]) -> ClosedRange<Double> {
        guard let lo = v.min(), let hi = v.max() else { return 0...1 }
        let pad = max(1, (hi - lo) * 0.1)
        return max(0, lo - pad)...(hi + pad)
    }

    private func delta(_ v: Double) -> String {
        let r = (v * 10).rounded() / 10
        return (r >= 0 ? "+" : "") + nf(r)
    }
}


/// Calendrier des séances : semaine, mois, année
struct CalendarCard: View {
    @Environment(Store.self) private var store
    @Binding var view: Int
    @State private var toDelete: LogItem?
    @State private var editLog: LogItem?
    /// Date affichée : on recule et on avance dans le temps, ou on choisit une date précise
    @Binding var anchor: Date
    @State private var pickDate = false
    @State private var scroller = false
    private var cal: Calendar {
        var c = Calendar(identifier: .iso8601)
        c.locale = .current
        c.timeZone = .current
        return c
    }

    var body: some View {
        content.deleteLogConfirmation($toDelete, store: store)
            .sheet(item: $editLog) { l in LogEditor(log: l).environment(store) }
    }

    @ViewBuilder private var content: some View {
        let byDate = Dictionary(store.data.logs.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })
        VStack(alignment: .leading, spacing: 12) {
            Picker("Vue", selection: $view) {
                Text("Jour").tag(0)
                Text("Semaine").tag(1)
                Text("Mois").tag(2)
                Text("Année").tag(3)
            }
            .pickerStyle(.segmented)
            navBar
            switch view {
            case 0: dayDetail(byDate)
            case 1: week(byDate)
            case 3: year()
            default: month(byDate)
            }
        }
        .padding(16)
        .card()
        .padding(.vertical, 4)
    }

    private var unit: Calendar.Component { [Calendar.Component.day, .weekOfYear, .month, .year][view] }

    /// ‹ période précédente · titre (toucher pour choisir une date) · période suivante ›
    private var navBar: some View {
        HStack(spacing: 6) {
            Button { move(-1) } label: { Image(systemName: "chevron.left").font(.headline.bold()).frame(width: 36, height: 36) }
                .accessibilityLabel("Période précédente").accessibilityIdentifier("cal-prec")
            VStack(spacing: 2) {
                Button { scroller = true } label: {
                    HStack(spacing: 4) {
                        Text(title).font(.title3.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.7)
                        Image(systemName: "calendar").font(.subheadline)
                    }
                    .frame(maxWidth: .infinity)
                }
                // Hors de la période actuelle : un lien discret sous le titre pour y revenir
                if !cal.isDate(anchor, equalTo: Date(), toGranularity: unit) {
                    Button { withAnimation(.snappy) { anchor = Date() } } label: {
                        Label("Revenir à aujourd'hui", systemImage: "arrow.uturn.backward").font(.caption.weight(.heavy))
                    }
                    .foregroundStyle(T.accent)
                    .accessibilityIdentifier("cal-aujourdhui")
                }
            }
            .accessibilityHint("Faire défiler les mois ou choisir une date").accessibilityIdentifier("cal-date")
            Button { move(1) } label: { Image(systemName: "chevron.right").font(.headline.bold()).frame(width: 36, height: 36) }
                .accessibilityLabel("Période suivante").accessibilityIdentifier("cal-suiv")
        }
        .buttonStyle(.plain)
        .foregroundStyle(T.ink)
        .fullScreenCover(isPresented: $scroller) {
            MonthScroller(anchor: anchor) { d in withAnimation(.snappy) { anchor = d; view = 0 } }
                .environment(store)
        }
        .sheet(isPresented: $pickDate) {
            NavigationStack {
                DatePicker("Date", selection: $anchor, displayedComponents: .date)
                    .datePickerStyle(.graphical).tint(T.accent).padding()
                    .navigationTitle("Aller à une date").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { pickDate = false } } }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var title: String {
        switch view {
        case 0: return anchor.formatted(.dateTime.weekday(.wide).day().month(.wide)).capitalized
        case 1:
            let i = cal.dateInterval(of: .weekOfYear, for: anchor)
            let a = i?.start ?? anchor, b = cal.date(byAdding: .day, value: 6, to: a) ?? anchor
            return a.formatted(.dateTime.day().month(.abbreviated)) + " – " + b.formatted(.dateTime.day().month(.abbreviated))
        case 3: return String(cal.component(.year, from: anchor))
        default: return anchor.formatted(.dateTime.month(.wide).year()).capitalized
        }
    }

    private func move(_ n: Int) {
        Haptics.tap()
        withAnimation(.snappy) { anchor = cal.date(byAdding: unit, value: n, to: anchor) ?? anchor }
    }

    /// Un jour précis : la séance faite (exercices, charges, ressenti) ou ce qui était prévu
    private func dayDetail(_ byDate: [String: LogItem]) -> some View {
        let log = byDate[D.string(anchor)]
        let plan = planned(anchor)
        return VStack(alignment: .leading, spacing: 10) {
            dayWorkout(log, plan)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func dayWorkout(_ log: LogItem?, _ plan: Day?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let log {
                HStack {
                    Text(P.day(log.day).titleL).font(.headline)
                    Spacer()
                    Text("Faite").font(.caption.weight(.heavy)).foregroundStyle(T.ok)
                }
                ForEach(Array(log.entries.enumerated()), id: \.offset) { _, e in
                    HStack {
                        Text(P.name(e.ex)).font(.subheadline.weight(.semibold))
                        Spacer()
                        if e.kg > 0 { Text("\(nf(e.kg)) kg").font(.subheadline.monospacedDigit()).foregroundStyle(T.sub) }
                        Image(systemName: e.res == "skip" ? "xmark.circle" : (e.res == "part" ? "circle.lefthalf.filled" : "checkmark.circle.fill"))
                            .foregroundStyle(e.res == "skip" ? T.sub : T.ok)
                    }
                }
                HStack {
                    Button { editLog = log } label: { Label("Modifier", systemImage: "square.and.pencil") }
                        .accessibilityIdentifier("modifier-seance")
                    Spacer()
                    Button(role: .destructive) { toDelete = log } label: { Label("Supprimer", systemImage: "trash") }
                }
                .buttonStyle(.borderless)
                .font(.subheadline.weight(.semibold)).padding(.top, 4)
            } else if let a = store.absence(on: anchor) {
                Label(a.kind == "blessure" ? L("Blessure") : L("Vacances"), systemImage: a.kind == "blessure" ? "bandage.fill" : "beach.umbrella.fill")
                    .font(.headline).foregroundStyle(T.sub)
            } else if let plan {
                Text(plan.titleL).font(.headline)
                Text(anchor >= Calendar.current.startOfDay(for: Date()) ? L("Prévue") : L("Pas faite")).font(.subheadline).foregroundStyle(T.sub)
            } else {
                Text("Repos").font(.headline).foregroundStyle(T.sub)
            }
        }
    }

    private func planned(_ d: Date) -> Day? { store.plannedDay(on: D.string(d)) }

    private func month(_ byDate: [String: LogItem]) -> some View {
        let now = anchor
        let start = cal.dateInterval(of: .month, for: now)?.start ?? now
        let n = cal.range(of: .day, in: .month, for: now)?.count ?? 30
        let lead = (cal.component(.weekday, from: start) + 5) % 7
        let cells: [Date?] = Array(repeating: nil, count: lead) + (0..<n).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
        let count = cells.compactMap { $0 }.filter { byDate[D.string($0)] != nil }.count
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Spacer()
                Text(count > 1 ? String(localized: "\(count) séances") : count == 1 ? L("1 séance") : L("0 séance")).font(.subheadline).foregroundStyle(T.sub)
            }
            // Grille simple (pas de LazyVGrid dans une List : boucle de mise en page puis plantage sous iOS 26)
            let rows = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<min($0 + 7, cells.count)]) }
            VStack(spacing: 6) {
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { i in
                        Text(RappelPlanner.dayLetters[i]).font(.caption.bold()).foregroundStyle(T.sub).frame(maxWidth: .infinity)
                    }
                }
                ForEach(rows.indices, id: \.self) { r in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { c in
                            Group {
                                if c < rows[r].count, let d = rows[r][c] { dayCell(d, byDate) } else { Color.clear.frame(height: 46) }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            HStack(spacing: 14) {
                legend(T.accent, L("Haut"), dashed: false)
                legend(T.ink, L("Bas"), dashed: false)
                legend(Color(hex: 0xA8A8A3), L("Prévue"), dashed: true)
                if store.data.absences.isEmpty == false { legend(T.line, L("Absence"), dashed: false) }
            }
            .font(.caption)
        }
    }

    private func dayCell(_ d: Date, _ byDate: [String: LogItem]) -> some View {
        let key = D.string(d)
        let log = byDate[key]
        let today = cal.isDateInToday(d)
        let future = d > Date() && !today
        let plan = planned(d)
        let away = store.absence(on: d) != nil
        let fill: Color = log.map { P.day($0.day).upper ? T.accent : T.ink } ?? (away ? T.line : .clear)
        return Button {
            Haptics.tap()
            withAnimation(.snappy) { anchor = d; view = 0 }
        } label: {
          Text("\(cal.component(.day, from: d))")
            .font(.subheadline.weight(.bold))
            .foregroundStyle(log != nil ? .white : (today ? T.accent : (future ? T.ink : Color(hex: 0x8A8A8E))))
            .frame(width: 38, height: 38)
            .background(Circle().fill(fill))
            // Maintenir le jour d'une séance : la supprimer (après confirmation)
            .contentShape(.contextMenuPreview, Circle())
            .overlay(Circle().strokeBorder(today && log == nil ? T.accent : .clear, lineWidth: 2))
            .overlay(Circle().strokeBorder(Color(hex: 0xA8A8A3), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                .opacity(future && plan != nil && log == nil ? 1 : 0))
            // Toute la case se touche (≥ 44 pt, norme Apple), pas seulement le rond du chiffre
            .frame(maxWidth: .infinity, minHeight: 46)
            .contentShape(Rectangle())
        }
        // Toucher un jour : son détail ; maintenir le jour d'une séance : la modifier ou la supprimer
        .buttonStyle(.plain)
        .accessibilityIdentifier("jour-" + key)
        .contextMenu {
            if let log {
                Button { editLog = log } label: { Label("Modifier la séance", systemImage: "square.and.pencil") }
                Button(role: .destructive) { toDelete = log } label: { Label("Supprimer la séance", systemImage: "trash") }
            }
        }
    }

    private func legend(_ c: Color, _ t: String, dashed: Bool) -> some View {
        HStack(spacing: 5) {
            if dashed {
                Circle().strokeBorder(c, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2])).frame(width: 12, height: 12)
            } else {
                Circle().fill(c).frame(width: 12, height: 12)
            }
            Text(t).foregroundStyle(Color(hex: 0x3A3A3C))
        }
    }

    private func week(_ byDate: [String: LogItem]) -> some View {
        let start = cal.dateInterval(of: .weekOfYear, for: anchor)?.start ?? anchor
        let days = (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
        return VStack(spacing: 0) {
            ForEach(days, id: \.self) { d in
                let log = byDate[D.string(d)]
                let plan = planned(d)
                Button {
                    Haptics.tap()
                    withAnimation(.snappy) { anchor = d; view = 0 }
                } label: {
                HStack(spacing: 12) {
                    VStack(spacing: 0) {
                        Text(d.formatted(.dateTime.weekday(.abbreviated))).font(.caption2.bold()).textCase(.uppercase).foregroundStyle(T.sub)
                        Text("\(cal.component(.day, from: d))").font(.headline)
                    }
                    .frame(width: 44)
                    Circle().fill(log != nil ? (P.day(log!.day).upper ? T.accent : T.ink) : (plan != nil ? Color(hex: 0xD6D6D1) : T.line))
                        .frame(width: 10, height: 10)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(log.map { P.day($0.day).titleL } ?? plan?.titleL ?? (store.absence(on: d).map { $0.kind == "blessure" ? L("Blessure") : L("Vacances") } ?? L("Repos")))
                            .font(.subheadline.bold()).foregroundStyle(log == nil && plan == nil ? Color(hex: 0x8A8A8E) : T.ink)
                        Text(log != nil ? L("Faite") : (plan != nil ? String(localized: "Prévue · ≈ \(P.dayMinutes(plan!, week: store.week)) min") : ""))
                            .font(.caption).foregroundStyle(T.sub)
                    }
                    Spacer()
                    if log != nil { Image(systemName: "checkmark.circle.fill").foregroundStyle(T.ok) }
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(Color(hex: 0xC4C4C0))
                }
                .padding(.vertical, 8)
                .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("semaine-" + D.string(d))
                .contextMenu {
                    if let log {
                        Button { editLog = log } label: { Label("Modifier la séance", systemImage: "square.and.pencil") }
                        Button(role: .destructive) { toDelete = log } label: { Label("Supprimer la séance", systemImage: "trash") }
                    }
                }
                if d != days.last { Divider() }
            }
        }
    }

    private func year() -> some View {
        let y = cal.component(.year, from: anchor)
        // Nombre de séances (entraînements) du mois
        let counts = (1...12).map { m in store.data.logs.filter { $0.date.hasPrefix(String(format: "%04d-%02d", y, m)) }.count }
        let mx = max(counts.max() ?? 1, 1)
        let names = Calendar.current.shortMonthSymbols
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Spacer()
                Text("\(counts.reduce(0, +)) séances").font(.subheadline).foregroundStyle(T.sub)
            }
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
              ForEach(0..<4, id: \.self) { r in
               GridRow {
                ForEach((r * 3)..<(r * 3 + 3), id: \.self) { i in
                    // Toucher un mois : ouvrir la vue Mois sur ce mois
                    Button {
                        Haptics.tap()
                        withAnimation(.snappy) {
                            anchor = cal.date(from: DateComponents(year: y, month: i + 1, day: 1)) ?? anchor
                            view = 2
                        }
                    } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(names[i]).font(.caption.bold()).foregroundStyle(T.sub)
                        Text(counts[i] > 0 ? "\(counts[i])" : "–").font(T.display(28)).foregroundStyle(counts[i] > 0 ? T.ink : Color(hex: 0xA8A8A3))
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(T.line)
                                Capsule().fill(T.accent).frame(width: g.size.width * CGFloat(counts[i]) / CGFloat(mx))
                            }
                        }
                        .frame(height: 5)
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(T.bg))
                    .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: "\(Calendar.current.monthSymbols[i]) : \(counts[i])"))
                    .accessibilityHint(Text("Voir ce mois"))
                    .accessibilityIdentifier("annee-mois-\(i + 1)")
                }
               }
              }
            }
        }
    }
}

extension View {
    /// Confirmation avant de supprimer une séance ; l'XP qu'elle rapportait est retirée (elle est recalculée à partir des séances)
    func deleteLogConfirmation(_ log: Binding<LogItem?>, store: Store) -> some View {
        alert("Supprimer cette séance ?", isPresented: Binding(get: { log.wrappedValue != nil }, set: { if !$0 { log.wrappedValue = nil } }),
              presenting: log.wrappedValue) { l in
            Button("Supprimer", role: .destructive) { store.deleteLog(l.id); Haptics.success() }
            Button("Annuler", role: .cancel) {}
        } message: { l in
            Text("\(D.label(l.date)) · \(P.day(l.day).titleL). L'XP gagnée avec cette séance sera retirée.")
        }
    }
}
