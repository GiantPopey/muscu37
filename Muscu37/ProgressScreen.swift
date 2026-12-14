import SwiftUI
import Charts

struct ChartPoint: Identifiable {
    let id = UUID()
    let date: Date
    let kg: Double
}

struct ProgressScreen: View {
    @Environment(Store.self) private var store
    @State private var wDate = Date()
    @State private var wKg: Double?
    @State private var exKey = ""
    @State private var importText = ""
    @State private var importMsg = ""
    @State private var nutrition: Sante.Nutrition?

    var body: some View {
        NavigationStack {
            List {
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
                        Text(delta(l.kg - wk[wk.count - 2].kg) + " kg vs semaine précédente")
                            .font(.subheadline).foregroundColor(.secondary)
                    }
                }
                Chart(wk) { p in
                    LineMark(x: .value("Semaine", p.date), y: .value("kg", p.kg))
                        .interpolationMethod(.monotone)
                    PointMark(x: .value("Semaine", p.date), y: .value("kg", p.kg))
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
                    macro("Protéines", n.protein)
                    macro("Glucides", n.carbs)
                    macro("Lipides", n.fat)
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
                l.entries.filter { $0.ex == parts[0] && $0.fmt == parts[1] }.map { ChartPoint(date: D.date(l.date), kg: $0.kg) }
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
                        LineMark(x: .value("Date", p.date), y: .value("kg", p.kg))
                        PointMark(x: .value("Date", p.date), y: .value("kg", p.kg))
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
                    Text("\(D.label(l.date)) · \(P.day(l.day).title) · sem. \(l.week)")
                    Text("\(l.entries.count) charges notées").font(.caption).foregroundColor(.secondary)
                }
                .swipeActions {
                    Button("Supprimer", role: .destructive) { store.deleteLog(l.id) }
                }
            }
        } header: {
            Text("Séances enregistrées")
        }
    }

    private var backupSection: some View {
        Section {
            ShareLink(item: store.exportJSON()) {
                Label("Exporter mes données", systemImage: "square.and.arrow.up")
            }
            TextField("Colle ici une sauvegarde (app web ou iPhone)", text: $importText, axis: .vertical)
                .lineLimit(2...6)
            Button("Importer la sauvegarde") {
                if let n = store.importJSON(importText) {
                    importMsg = "\(n) séances importées."
                    importText = ""
                    exKey = store.exerciseKeys.first ?? ""
                } else {
                    importMsg = "Texte non reconnu."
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
        let f = p[1] == "37" ? "3/7" : (p[1] == "cl" ? "classique" : p[1])
        return P.name(p[0]) + " · " + f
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
