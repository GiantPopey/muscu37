import SwiftUI

/// Corriger un exercice d'une séance enregistrée : résultat, charge, dernière série, ressenti
struct EntryEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var entry: Entry
    private let depart: Entry
    /// Séries prévues (Force et classique), durée prévue (vélo)
    private let series: Int, minutes: Int
    /// Pas encore dans la séance : rien à retirer
    private let nouveau: Bool
    private let enregistrer: (Entry) -> Void
    private let retirer: () -> Void
    private var cardio: Bool { entry.fmt.hasPrefix("cardio") }

    init(entry: Entry, series: Int, minutes: Int, nouveau: Bool, enregistrer: @escaping (Entry) -> Void, retirer: @escaping () -> Void) {
        _entry = State(initialValue: entry)
        depart = entry
        self.series = series; self.minutes = minutes; self.nouveau = nouveau
        self.enregistrer = enregistrer; self.retirer = retirer
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Résultat").sectionLabel().padding(.horizontal, 4)
                    Picker("Résultat", selection: Binding(get: { entry.result }, set: choisir)) {
                        Text(cardio ? L("Fait") : L("Tout fait")).tag("ok")
                        Text("En partie").tag("part")
                        Text("Non fait").tag("skip")
                    }
                    .pickerStyle(.segmented)
                    if entry.result != "skip" {
                        // Vélo : durée, calories, résistance, distance (pas de charge)
                        if cardio { CardioFields(data: $entry, fractionne: entry.fmt == "cardioF", last: nil, arrete: minutes).padding(.top, 10) } else { reglages.padding(.top, 10) }
                        Text("Comment c'était ?").sectionLabel().padding(.horizontal, 4).padding(.top, 12)
                        let hints = cardio ? T.cardioHints : T.feelHints
                        VStack(spacing: 8) {
                            FeelChips(feel: $entry.feel, hints: hints, ex: entry.ex)
                            if let f = entry.feel, hints.indices.contains(f) { Text(hints[f]).font(.footnote).foregroundStyle(T.sub).multilineTextAlignment(.center) }
                        }
                        .padding(14).card()
                    }
                }
                .padding(.horizontal, 20).padding(.vertical, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) { boutons }
            .pageProgres(P.name(entry.ex, fmt: entry.fmt))
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { hideKeyboard() }
                }
            }
            .formulaire(modifie: entry != depart)
        }
    }

    private func choisir(_ s: String) {
        entry.res = s
        entry.ok = s == "ok"
        entry.last = s != "part" || cardio ? nil : entry.last ?? (entry.fmt == "37" ? [7, 6] : [max(series - 1, 0)])
        if s == "skip" { entry.feel = nil }
    }

    private var reglages: some View {
        VStack(spacing: 0) {
            let cran = P.step(entry.ex)
            ligne(L("Charge"), moins: entry.kg > cran ? { entry.kg -= cran } : nil, plus: { entry.kg = Store.clampKg(entry.kg + cran) ?? entry.kg }) {
                HStack(spacing: 3) {
                    TextField("kg", value: Binding(get: { entry.kg }, set: { entry.kg = Store.clampKg($0) ?? entry.kg }), format: .number.precision(.fractionLength(0...1)))
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(minWidth: 48).fixedSize()
                        .accessibilityLabel(Text("Charge")).accessibilityIdentifier("corriger-charge")
                    Text("kg").fixedSize()
                }
            }
            if entry.result == "part" {
                if entry.fmt == "37" {
                    ForEach(0..<2, id: \.self) { c in Divider(); cycle(c) }
                } else {
                    let n = min(entry.last?.first ?? 0, series)
                    Divider()
                    ligne(L("Séries réussies"), moins: n > 0 ? { entry.last = [n - 1] } : nil, plus: n < series ? { entry.last = [n + 1] } : nil) { Text("\(n)").frame(minWidth: 36) }
                }
            }
        }
        .padding(.horizontal, 18).card()
    }

    /// Dernière série réussie d'un cycle 3-4-5-6-7 ; 2 (affiché « – ») : 2e cycle pas commencé, comme le note le coach
    private func cycle(_ c: Int) -> some View {
        let l = entry.last ?? [], n = c < l.count ? l[c] : 2, bas = c == 0 ? 3 : 2
        func noter(_ v: Int) {
            var x = [l.first ?? 7, l.count > 1 ? l[1] : 2]
            x[c] = v
            entry.last = x[1] > 2 ? x : [x[0]]
        }
        return ligne(String(localized: "Dernière série, cycle \(c + 1)"), moins: n > bas ? { noter(n - 1) } : nil, plus: n < 7 ? { noter(n + 1) } : nil) {
            Text(n > 2 ? "\(n)" : "–").frame(minWidth: 36)
        }
    }

    /// Nom à gauche, « − valeur + » à droite ; sans action, le bouton est pâle
    private func ligne(_ nom: String, moins: (() -> Void)?, plus: (() -> Void)?, @ViewBuilder valeur: @escaping () -> some View) -> some View {
        CoteACote {
            Text(nom).font(.body.weight(.semibold)).foregroundStyle(T.ink)
        } b: {
            HStack(spacing: 0) {
                bouton("minus", L("Diminuer") + ", " + nom, moins)
                valeur().font(.body.weight(.bold).monospacedDigit()).foregroundStyle(T.ink)
                bouton("plus", L("Augmenter") + ", " + nom, plus)
            }
            .background(Capsule().fill(Color(hex: 0xF1F1EE)))
        }
        .padding(.vertical, 8).frame(minHeight: 62)
    }

    private func bouton(_ icone: String, _ nom: String, _ action: (() -> Void)?) -> some View {
        Button { Haptics.tap(); action?() } label: {
            Image(systemName: icone).font(.callout.weight(.bold)).foregroundStyle(T.ink).frame(width: 36, height: 40).contentShape(Rectangle().inset(by: -4))
        }
        .buttonStyle(Nu()).disabled(action == nil).opacity(action == nil ? 0.3 : 1).accessibilityLabel(nom)
    }

    private var boutons: some View {
        VStack(spacing: 10) {
            if !nouveau {
                Button { retirer(); dismiss() } label: { Text("Retirer de cette séance").foregroundStyle(T.accent) }
                    .buttonStyle(SecondaryButton()).accessibilityIdentifier("retirer-exercice")
            }
            Button("Enregistrer") {
                // Mêmes limites qu'à l'import (300 min, 5 000 kcal…)
                if cardio, entry != depart { var e = entry; entry.copyCardio(to: &e); entry = e }
                enregistrer(entry)
                dismiss()
            }
            .buttonStyle(PrimaryButton()).accessibilityIdentifier("enregistrer-exercice")
        }
        .padding(.horizontal, 20).padding(.vertical, 12).background(T.bg)
    }
}
