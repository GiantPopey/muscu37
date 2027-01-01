import Charts
import SwiftUI

/// Un exercice suivi (« exercice|format ») : sa charge à chaque séance ou, pour le vélo, la mesure choisie
struct SuiviExercice {
    struct Point: Identifiable {
        var id: String
        var date: Date
        var valeur: Double
        var feel: Int?
    }
    var points: [Point] = []
    let ex: String, fmt: String, unite: String
    var cardio: Bool { fmt.hasPrefix("cardio") }

    init(_ store: Store, _ cle: String, _ mesure: String) {
        let p = cle.split(separator: "|").map(String.init)
        guard p.count == 2 else { ex = ""; fmt = ""; unite = "kg"; return }
        ex = p[0]; fmt = p[1]
        let velo = p[1].hasPrefix("cardio")
        unite = velo ? ["resist": L("niv."), "mins": "min", "km": "km"][mesure] ?? "kcal" : "kg"
        for l in store.data.logs {
            for (i, e) in l.entries.enumerated() where e.ex == p[0] && e.fmt == p[1] && e.result != "skip" {
                guard let v = Self.valeur(e, l, velo ? mesure : "kg") else { continue }
                points.append(Point(id: l.id + "-\(i)", date: D.date(l.date), valeur: v, feel: e.feel))
            }
        }
        points.sort { ($0.date, $0.id) < ($1.date, $1.id) }
    }

    /// Vélo : une séance sans cette valeur notée est absente de la courbe
    private static func valeur(_ e: Entry, _ l: LogItem, _ mesure: String) -> Double? {
        switch mesure {
        case "kg": return e.kg
        case "resist": return e.resist?.first.flatMap { $0 > 0 ? Double($0) : nil }
        case "mins": return Double(e.mins ?? Int(Series.planned(e, in: l)))
        case "km": return e.km
        default: return e.kcal.map(Double.init)
        }
    }

    var nom: String? { ex.isEmpty ? nil : P.name(ex, fmt: fmt) }
    var dernier: String? { points.last.map { nf($0.valeur) + " " + unite } }
    var delta: Double { (points.last?.valeur ?? 0) - (points.first?.valeur ?? 0) }
    var ecart: String { signe(delta) + " " + unite }
}

struct ChargesPage: View {
    @Environment(Store.self) private var store
    @Binding var exKey: String
    @Binding var mesure: String

    var body: some View {
        let c = SuiviExercice(store, exKey, mesure)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                if store.exerciseKeys.isEmpty {
                    CarteVide(titre: L("Pas encore de séance"), texte: L("Tes courbes commencent à ta première séance enregistrée.")).card()
                } else {
                    carte(c)
                    if !c.points.isEmpty { dernieres(c) }
                    Text("Touche le nom de l'exercice pour en voir un autre.").font(.subheadline).foregroundStyle(T.sub).padding(.horizontal, 4)
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .pageProgres(L("Charges"))
    }

    private func carte(_ c: SuiviExercice) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Menu {
                Picker("Exercice", selection: $exKey) {
                    ForEach(store.exerciseKeys, id: \.self) { k in Text(nom(k)).tag(k) }
                }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(c.nom ?? "").font(.body.weight(.semibold)).foregroundStyle(T.ink)
                        if !c.cardio { Text(P.fmtLabel(c.fmt)).font(.footnote).foregroundStyle(T.sub) }
                    }
                    .multilineTextAlignment(.leading)
                    Spacer()
                    Image(systemName: "chevron.down").font(.callout.weight(.semibold)).foregroundStyle(T.sub)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityHint(Text("Choisir un autre exercice")).accessibilityIdentifier("charges-exercice")
            if c.cardio {
                Picker("Suivre", selection: $mesure) {
                    Text("Calories").tag("kcal"); Text("Résistance").tag("resist"); Text("Durée").tag("mins"); Text("Distance").tag("km")
                }
                .pickerStyle(.segmented)
            }
            if let d = c.dernier, let un = c.points.first {
                CoteACote(alignement: .firstTextBaseline) {
                    Text(d).font(.system(.largeTitle, weight: .heavy)).foregroundStyle(T.ink)
                } b: {
                    if c.points.count > 1 {
                        Text("\(c.ecart) depuis le \(un.date.formatted(.dateTime.day().month(.abbreviated)))")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(c.delta > 0 ? T.ok : T.sub)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .monospacedDigit()
                CourbeView(points: c.points, unite: c.unite).frame(height: 130)
            } else {
                CarteVide(titre: L("Rien de noté"), texte: L("Note cette valeur en fin de vélo pour voir ta progression.")).padding(.horizontal, -18)
            }
        }
        .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 16).card()
    }

    /// Toutes les séances de la courbe, la plus récente d'abord
    @ViewBuilder private func dernieres(_ c: SuiviExercice) -> some View {
        let p = Array(c.points.reversed())
        Text("Dernières séances").sectionLabel().padding(.horizontal, 4).padding(.top, 8)
        LazyVStack(spacing: 0) {
            ForEach(p) { x in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(nf(x.valeur)) \(c.unite)").font(.body.weight(.medium)).foregroundStyle(T.ink)
                    Text(JourTexte.long(x.date) + (x.feel.flatMap { T.feelLabels.indices.contains($0) ? " · " + T.feelLabels[$0] : nil } ?? "")).font(.subheadline).foregroundStyle(T.sub)
                }
                .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
                .overlay(alignment: .bottom) { if x.id != p.last?.id { T.line.frame(height: 1) } }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 18).card()
    }

    private func nom(_ k: String) -> String {
        let p = k.split(separator: "|").map(String.init)
        guard p.count == 2 else { return k }
        return P.name(p[0]) + " · " + P.fmtLabel(p[1])
    }
}

/// SuiviExercice framboise des charges et du poids : peu de repères, les valeurs exactes sont dessous
struct CourbeView: View {
    let points: [SuiviExercice.Point]
    let unite: String
    var body: some View {
        Chart(points) { p in
            LineMark(x: .value(L("Date"), p.date), y: .value(unite, p.valeur))
                .lineStyle(StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)).foregroundStyle(T.accent)
            if points.count < 40 { PointMark(x: .value(L("Date"), p.date), y: .value(unite, p.valeur)).symbolSize(90).foregroundStyle(T.accent) }
        }
        .chartYScale(domain: echelle)
        .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { _ in AxisValueLabel().foregroundStyle(T.sub) } }
        .chartXScale(range: .plotDimension(padding: 10))
        // La première et la dernière date, sans les couper
        .chartXAxis {
            AxisMarks(values: bornes) { v in AxisValueLabel(format: .dateTime.day().month(.abbreviated), anchor: v.index == 0 ? .topLeading : .topTrailing).foregroundStyle(T.sub) }
        }
    }

    private var bornes: [Date] {
        guard let a = points.first?.date, let b = points.last?.date else { return [] }
        return a == b ? [a] : [a, b]
    }

    /// Échelle lisible même avec un seul point : au moins 2 kg d'amplitude, marge de 10 %.
    private var echelle: ClosedRange<Double> {
        let v = points.map(\.valeur)
        guard let lo = v.min(), let hi = v.max() else { return 0...1 }
        let pad = max(1, (hi - lo) * 0.1)
        return max(0, lo - pad)...(hi + pad)
    }
}
