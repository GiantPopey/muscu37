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
    @State private var nutrition: Sante.Nutrition?
    /// Calendrier : vue (0 jour … 3 année) et date affichée ; les apports de Santé suivent le jour affiché en vue Jour
    @State private var calView = 2
    @State private var calAnchor = Date()
    private var jourApports: Date { calView == 0 ? calAnchor : Date() }
    private var apportsDuJour: Bool { Calendar.current.isDateInToday(jourApports) }
    @State private var toDelete: LogItem?
    @State private var editLog: LogItem?

    var body: some View {
        NavigationStack {
            List {
                Section { CalendarCard(view: $calView, anchor: $calAnchor) }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                loadSection
                VolumeSection()
                CardioSection()
                weightSection
                weighInSection
                recentWeightsSection
                if Sante.enabled { nutritionSection }
                historySection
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
                    let ok = l.entries.filter { $0.result == "ok" }.count
                    Text(exercicesFaits(l.entries.filter { $0.result != "skip" }.count) + " · " + (ok == 1 ? L("1 réussi") : String(localized: "\(ok) réussis")))
                        .font(.caption).foregroundColor(.secondary)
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
