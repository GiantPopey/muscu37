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
    @State private var importText = ""
    @State private var importMsg = ""
    @State private var nutrition: Sante.Nutrition?
    @State private var toDelete: LogItem?
    @State private var exportSheet = false

    var body: some View {
        NavigationStack {
            List {
                Section { CalendarCard() }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                if Sante.enabled { nutritionSection }
                weightSection
                weighInSection
                recentWeightsSection
                loadSection
                historySection
                backupSection
            }
            .navigationTitle("Progrès")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { ProfileHeaderButton(size: 36) }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { hideKeyboard() }
                }
            }
            .task {
                guard Sante.enabled else { return }
                await Sante.shared.syncWeights(into: store)
                nutrition = await Sante.shared.todayNutrition()
            }
            .deleteLogConfirmation($toDelete, store: store)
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
                Text("Aucun repas enregistré dans Santé aujourd'hui.").foregroundColor(.secondary)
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
        let pts: [ChartPoint] = parts.count == 2
            ? store.data.logs.flatMap { l in
                l.entries.filter { $0.ex == parts[0] && $0.fmt == parts[1] && $0.result != "skip" }.map { ChartPoint(date: D.date(l.date), kg: $0.kg) }
            }.sorted { $0.date < $1.date }
            : []
        return Section("Charges") {
            if keys.isEmpty {
                Text("Enregistre une séance pour voir tes courbes.").foregroundColor(.secondary)
            } else {
                Picker("Exercice", selection: $exKey) {
                    ForEach(keys, id: \.self) { k in Text(keyLabel(k)).tag(k) }
                }
                if let f = pts.first, let l = pts.last {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(nf(l.kg)) kg").font(.largeTitle.bold())
                        Text("départ \(nf(f.kg)) kg" + (pts.count > 1 ? ", " + delta(l.kg - f.kg) + " kg" : ""))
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
            // On choisit ce qu'on exporte (séances, pesées, programme)
            Button { exportSheet = true } label: {
                Label("Exporter mes données…", systemImage: "square.and.arrow.up")
            }
            .sheet(isPresented: $exportSheet) { ExportSheet().environment(store) }
            TextField("Colle ici une sauvegarde (app web ou iPhone)", text: $importText, axis: .vertical)
                .lineLimit(2...6)
            Button("Importer la sauvegarde") {
                if let n = store.importJSON(importText) {
                    importMsg = String(localized: "\(n) séances importées.")
                    importText = ""
                    exKey = store.exerciseKeys.first ?? ""
                } else {
                    importMsg = L("Texte non reconnu.")
                }
                hideKeyboard()
            }
            .disabled(importText.isEmpty)
            if !importMsg.isEmpty {
                Text(importMsg).font(.footnote).foregroundColor(.secondary)
            }
        } header: {
            Text("Sauvegarde")
        } footer: {
            Text("Tes données restent sur ce téléphone. Exporte-les de temps en temps : si l'app est supprimée, elles sont perdues.")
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
    @State private var view = 1
    @State private var toDelete: LogItem?
    private var cal: Calendar {
        var c = Calendar(identifier: .iso8601)
        c.locale = Locale(identifier: "fr_BE")
        c.timeZone = .current
        return c
    }

    var body: some View {
        content.deleteLogConfirmation($toDelete, store: store)
    }

    @ViewBuilder private var content: some View {
        let byDate = Dictionary(store.data.logs.map { ($0.date, $0) }, uniquingKeysWith: { a, _ in a })
        VStack(alignment: .leading, spacing: 12) {
            Picker("Vue", selection: $view) {
                Text("Semaine").tag(0)
                Text("Mois").tag(1)
                Text("Année").tag(2)
            }
            .pickerStyle(.segmented)
            switch view {
            case 0: week(byDate)
            case 2: year()
            default: month(byDate)
            }
        }
        .padding(16)
        .card()
        .padding(.vertical, 4)
    }

    private func planned(_ d: Date) -> Day? {
        let wd = (cal.component(.weekday, from: d) + 5) % 7 + 1
        let ids = [1: "lun", 2: "mar", 4: "jeu", 6: "sam"]
        return ids[wd].map { P.day($0) }
    }

    private func month(_ byDate: [String: LogItem]) -> some View {
        let now = Date()
        let start = cal.dateInterval(of: .month, for: now)?.start ?? now
        let n = cal.range(of: .day, in: .month, for: now)?.count ?? 30
        let lead = (cal.component(.weekday, from: start) + 5) % 7
        let cells: [Date?] = Array(repeating: nil, count: lead) + (0..<n).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
        let count = cells.compactMap { $0 }.filter { byDate[D.string($0)] != nil }.count
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(now.formatted(.dateTime.month(.wide).year()).capitalized).font(.title3.weight(.heavy))
                Spacer()
                Text("\(count) séance\(count > 1 ? "s" : "")").font(.subheadline).foregroundStyle(T.sub)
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
                                if c < rows[r].count, let d = rows[r][c] { dayCell(d, byDate) } else { Color.clear.frame(height: 40) }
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
        let fill: Color = log.map { P.day($0.day).upper ? T.accent : T.ink } ?? .clear
        return Text("\(cal.component(.day, from: d))")
            .font(.subheadline.weight(.bold))
            .foregroundStyle(log != nil ? .white : (today ? T.accent : (future ? T.ink : Color(hex: 0x8A8A8E))))
            .frame(width: 38, height: 38)
            .background(Circle().fill(fill))
            // Maintenir le jour d'une séance : la supprimer (après confirmation)
            .contentShape(.contextMenuPreview, Circle())
            .contextMenu {
                if let log {
                    Button(role: .destructive) { toDelete = log } label: { Label("Supprimer la séance", systemImage: "trash") }
                }
            }
            .overlay(Circle().strokeBorder(today && log == nil ? T.accent : .clear, lineWidth: 2))
            .overlay(Circle().strokeBorder(Color(hex: 0xA8A8A3), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                .opacity(future && plan != nil && log == nil ? 1 : 0))
            .frame(height: 40)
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
        let start = cal.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        let days = (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
        return VStack(spacing: 0) {
            ForEach(days, id: \.self) { d in
                let log = byDate[D.string(d)]
                let plan = planned(d)
                HStack(spacing: 12) {
                    VStack(spacing: 0) {
                        Text(d.formatted(.dateTime.weekday(.abbreviated))).font(.caption2.bold()).textCase(.uppercase).foregroundStyle(T.sub)
                        Text("\(cal.component(.day, from: d))").font(.headline)
                    }
                    .frame(width: 44)
                    Circle().fill(log != nil ? (P.day(log!.day).upper ? T.accent : T.ink) : (plan != nil ? Color(hex: 0xD6D6D1) : T.line))
                        .frame(width: 10, height: 10)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(log.map { P.day($0.day).titleL } ?? plan?.titleL ?? L("Repos"))
                            .font(.subheadline.bold()).foregroundStyle(log == nil && plan == nil ? Color(hex: 0x8A8A8E) : T.ink)
                        Text(log != nil ? L("Faite") : (plan != nil ? String(localized: "Prévue · ≈ \(P.dayMinutes(plan!, week: store.week)) min") : ""))
                            .font(.caption).foregroundStyle(T.sub)
                    }
                    Spacer()
                    if log != nil { Image(systemName: "checkmark.circle.fill").foregroundStyle(T.ok) }
                }
                .padding(.vertical, 8)
                .contentShape(Rectangle())
                .contextMenu {
                    if let log {
                        Button(role: .destructive) { toDelete = log } label: { Label("Supprimer la séance", systemImage: "trash") }
                    }
                }
                if d != days.last { Divider() }
            }
        }
    }

    private func year() -> some View {
        let y = cal.component(.year, from: Date())
        let counts = (1...12).map { m in store.data.logs.filter { $0.date.hasPrefix(String(format: "%04d-%02d", y, m)) }.count }
        let mx = max(counts.max() ?? 1, 1)
        let names = Calendar.current.shortMonthSymbols
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(String(y))").font(.title3.weight(.heavy))
                Spacer()
                Text("\(counts.reduce(0, +)) séances").font(.subheadline).foregroundStyle(T.sub)
            }
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
              ForEach(0..<4, id: \.self) { r in
               GridRow {
                ForEach((r * 3)..<(r * 3 + 3), id: \.self) { i in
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
