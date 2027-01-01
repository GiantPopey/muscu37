import SwiftUI

/// Poids de corps : la moyenne par semaine, une pesée à ajouter, les dernières
struct PoidsPage: View {
    @Environment(Store.self) private var store
    @State private var date = Store.shared.maintenant()
    @State private var kg: Double?
    @State private var calendrier = false

    var body: some View {
        let semaines = store.weekly(), recentes = store.data.weights.sorted { $0.date > $1.date }.prefix(8)
        List {
            Section { moyenne(semaines) } header: { Text("Poids de corps, moyenne par semaine").sectionLabel() }
            Section { nouvelle(recentes.first?.kg) } footer: { Text("Pèse-toi 3 à 4 matins par semaine, à jeun.") }
            if !recentes.isEmpty {
                Section {
                    ForEach(Array(recentes)) { w in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(nf(w.kg)) kg").font(.body.weight(.medium)).foregroundStyle(T.ink)
                            Text(JourTexte.proche(D.date(w.date), store.maintenant()) + (w.source == "sante" ? L(", depuis Santé") : "")).font(.subheadline).foregroundStyle(T.sub)
                        }
                        .frame(minHeight: 44).accessibilityElement(children: .combine)
                        .swipeActions { Button("Supprimer", role: .destructive) { store.deleteWeight(w.id) } }
                    }
                } header: { Text("Dernières pesées").sectionLabel() } footer: { Text("Glisse une pesée vers la gauche pour la supprimer.") }
            }
        }
        .listStyle(.insetGrouped).listSectionSpacing(14)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("OK") { hideKeyboard() }
            }
        }
        .pageProgres(L("Poids de corps"))
    }

    @ViewBuilder private func moyenne(_ wk: [WeekPoint]) -> some View {
        if let l = wk.last {
            VStack(alignment: .leading, spacing: 10) {
                CoteACote(alignement: .firstTextBaseline) {
                    Text("\(nf(l.kg)) kg").font(.system(.largeTitle, weight: .heavy)).foregroundStyle(T.ink)
                } b: {
                    if let e = Store.ecartPoids(wk, now: store.maintenant()) {
                        Text(e).font(.subheadline.weight(.semibold)).foregroundStyle(T.sub).frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("ecart-poids")
                    }
                }
                CourbeView(points: wk.map { SuiviExercice.Point(id: D.string($0.date), date: $0.date, valeur: $0.kg) }, unite: "kg").frame(height: 120)
            }
            .padding(.vertical, 4)
        } else {
            CarteVide(titre: L("Pas encore de pesée"), texte: L("3 à 4 matins par semaine, à jeun.")).listRowInsets(EdgeInsets())
        }
    }

    @ViewBuilder private func nouvelle(_ derniere: Double?) -> some View {
        CoteACote {
            VStack(alignment: .leading, spacing: 0) {
                Text("Nouvelle pesée").font(.body.weight(.semibold)).foregroundStyle(T.ink)
                Button { withAnimation(.snappy) { calendrier.toggle() } } label: {
                    HStack(spacing: 4) {
                        Text(JourTexte.proche(date, store.maintenant()))
                        Image(systemName: "chevron.down").font(.caption2.weight(.bold)).rotationEffect(.degrees(calendrier ? 180 : 0))
                    }
                    .font(.subheadline).foregroundStyle(T.sub).frame(minHeight: 28).contentShape(Rectangle().inset(by: -6))
                }
                .buttonStyle(Nu())
                .accessibilityHint(Text("Changer la date")).accessibilityIdentifier("pesee-date")
            }
        } b: {
            HStack(spacing: 8) {
                TextField(value: $kg, format: .number.precision(.fractionLength(0...1)), prompt: Text(verbatim: (derniere.map(nf) ?? "–") + " kg")) { Text("Poids en kg") }
                    .keyboardType(.decimalPad).multilineTextAlignment(.center).monospacedDigit()
                    .frame(width: 92, height: 44).background(Capsule().fill(Color(hex: 0xF1F1EE)))
                    .accessibilityLabel(Text("Poids en kg"))
                Button("Ajouter") {
                    guard let v = kg, v > 20, v < 300 else { return Haptics.missing() }
                    store.addWeight(v, on: date)
                    kg = nil
                    hideKeyboard()
                    Haptics.tap()
                }
                .buttonStyle(PillButton(fill: T.ink, ink: .white)).fixedSize()
                .disabled(kg == nil).opacity(kg == nil ? 0.35 : 1)
            }
        }
        .frame(minHeight: 56)
        if calendrier {
            DatePicker("Date", selection: $date, in: ...store.maintenant(), displayedComponents: .date).datePickerStyle(.graphical).tint(T.accent)
        }
    }
}
