import SwiftUI

// MARK: Ressenti d'une étape terminée avec le coach

struct FeelTarget: Identifiable {
    var id: String { day + week + "\(block)" }
    var day: String
    var week: String
    var block: Int
}

struct StepFeelSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let target: FeelTarget
    /// Cochée depuis son numéro dans la liste, sans le coach : tout est proposé réussi
    var aLaMain = false
    let onDone: (Int) -> Void
    @State private var feels: [String: Int] = [:]
    @State private var states: [String: String] = [:]
    /// Cardio, facultatif : calories, résistance, distance affichées par l'appareil
    @State private var cardio = ExRes(state: "ok")
    /// Résultat à corriger : les boutons « Tout réussi / En partie » s'ouvrent
    @State private var corriger: Set<String> = []
    /// Ce que veut dire le dernier ressenti touché, à la place de la consigne
    @State private var sens: String?

    private var day: Day { P.day(target.day) }
    private var block: Block? {
        let b = day.blocks(target.week)
        return target.block < b.count ? b[target.block] : nil
    }
    /// Résultat proposé, d'après les séries vraiment finies : étape arrêtée avant la fin = « En partie », ou « Non fait » sans aucune série
    private func propose(_ x: String, _ d: Draft) -> ExRes {
        guard let b = block, !aLaMain else { return ExRes(state: "ok") }
        return Self.propose(store.actual(x, d), b, index: target.block, d)
    }
    static func propose(_ reel: String, _ b: Block, index: Int, _ d: Draft) -> ExRes {
        if b.kind == .cardio {
            // Vélo arrêté avant la fin : les minutes pédalées
            let m = Store.minutesVelo(d.times, block: index)
            if m >= Int(P.minutes(b)) { return ExRes(state: "ok") }
            var r = ExRes(state: m > 0 ? "part" : "skip")
            r.mins = m > 0 ? m : nil
            return r
        }
        return Store.partial(d.times, block: index, ex: reel, b: b) ?? ExRes(state: "skip")
    }

    var body: some View {
        let fmt = block.map { P.fmt($0, upper: day.upper, week: target.week) } ?? "37"
        let d = store.draft(target.day, target.week)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    let arretee = (block?.ex ?? []).contains { propose($0, d).state != "ok" }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(arretee ? String(localized: "Étape \(target.block + 1) arrêtée") : String(localized: "Étape \(target.block + 1) terminée"))
                            .font(.callout.weight(.medium)).foregroundStyle(T.sub).accessibilityIdentifier("etape-finie")
                        Text("Comment c'était ?").font(.largeTitle.weight(.heavy)).foregroundStyle(T.ink)
                        Text(sens ?? (block?.kind == .cardio ? L("Pense à ton souffle sur l'ensemble du vélo.") : L("Pense à la dernière série, la plus dure.")))
                            .font(.callout).foregroundStyle(T.sub).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 4)
                    if let b = block, Store.tooFast(d.times, block: target.block, b: b, fmt: fmt) { sansXP }
                    ForEach(block?.ex ?? [], id: \.self) { x in
                        carte(x, d, fmt)
                        if let b = block, b.kind == .cardio, etat(x, d) != "skip" { chiffres(x, b, d, fmt) }
                    }
                }
                .padding(.horizontal, 20).padding(.top, aLaMain ? 0 : 16).padding(.bottom, 16)
            }
            .background(T.bg)
            .toolbar(aLaMain ? .visible : .hidden, for: .navigationBar)
            .modifier(CroixSi(oui: aLaMain) { dismiss() })
            .safeAreaInset(edge: .bottom) { bas(d, fmt).padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 14) }
        }
        // Une touche par exercice, puis la suite s'ouvre toute seule (un court délai pour changer d'avis)
        .task(id: Choix(feels: feels, states: states, corriger: corriger)) {
            guard complet(d) else { return }
            try? await Task.sleep(for: .seconds(0.7))
            if !Task.isCancelled { save(fmt: fmt) }
        }
    }
    private struct Choix: Equatable { var feels: [String: Int], states: [String: String], corriger: Set<String> }

    private func etat(_ x: String, _ d: Draft) -> String { states[x] ?? propose(x, d).state }
    /// Exercices dont on attend le ressenti (aucune série faite : rien à dire)
    private func attendus(_ d: Draft) -> [String] { (block?.ex ?? []).filter { etat($0, d) != "skip" } }
    /// Un résultat en cours de correction arrête l'avance automatique : c'est « Continuer » qui enregistre
    private func complet(_ d: Draft) -> Bool {
        let a = attendus(d)
        return corriger.isEmpty && block?.kind != .cardio && !a.isEmpty && a.allSatisfy { feels[$0] != nil }
    }

    /// Vélo (chiffres à noter), correction ou rien de fait : « Continuer ». Sinon la réponse suffit, « Passer » pour ne pas répondre
    @ViewBuilder private func bas(_ d: Draft, _ fmt: String) -> some View {
        if block?.kind == .cardio || !corriger.isEmpty || attendus(d).isEmpty {
            Button("Continuer") { save(fmt: fmt) }.buttonStyle(PrimaryButton()).accessibilityIdentifier("continuer-ressenti")
        } else if complet(d) {
            Label("C'est noté", systemImage: "checkmark").font(.headline).foregroundStyle(T.ok).frame(maxWidth: .infinity, minHeight: 54)
        } else {
            Button("Passer") { save(fmt: fmt) }.buttonStyle(SecondaryButton()).accessibilityIdentifier("continuer-ressenti")
        }
    }

    /// Neutre : l'étape est bien enregistrée, et voici pourquoi elle ne rapporte rien
    private var sansXP: some View {
        HStack(spacing: 12) {
            Image(systemName: "info.circle").font(.title3).foregroundStyle(T.ink).frame(width: 36, height: 36).background(Circle().fill(T.line))
            VStack(alignment: .leading, spacing: 1) {
                Text("Enregistrée, sans XP").font(.subheadline.weight(.bold)).foregroundStyle(T.ink)
                Text(aLaMain ? "Cochée sans le coach" : "Finie trop vite pour compter").font(.subheadline).foregroundStyle(T.sub)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.vertical, 12).card()
        .accessibilityElement(children: .combine)
    }

    private func carte(_ x: String, _ d: Draft, _ fmt: String) -> some View {
        let real = store.actual(x, d), velo = block?.kind == .cardio
        let prevu = propose(x, d).state, etat = self.etat(x, d)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(P.name(real, fmt: fmt)).font(.headline).foregroundStyle(T.ink)
                Spacer()
                Text(velo ? nf(block.map(P.minutes) ?? 0) + L(" min") : nf(d.kg[x + "|" + fmt] ?? store.startKg(real, fmt) ?? 0) + " kg")
                    .font(.callout.monospacedDigit()).foregroundStyle(T.sub)
            }
            if corriger.contains(x) {
                Picker("Résultat", selection: Binding(get: { etat }, set: { states[x] = $0 })) {
                    Text("Tout réussi").tag("ok")
                    Text("En partie").tag("part")
                    if prevu == "skip" { Text("Non fait").tag("skip") }
                }
                .pickerStyle(.segmented)
            } else {
                HStack {
                    Text(resultat(etat)).font(.subheadline.weight(.semibold)).foregroundStyle(etat == "ok" ? T.ok : etat == "part" ? T.part : T.sub)
                        .accessibilityIdentifier("resultat-etape-\(x)")
                    Spacer()
                    Button { corriger.insert(x) } label: {
                        // Zone tactile de 44 points sans écarter les lignes
                        Text("Corriger").font(.subheadline.weight(.semibold)).foregroundStyle(T.sub).frame(minHeight: 28).contentShape(Rectangle().inset(by: -8))
                    }
                    .accessibilityIdentifier("corriger-\(x)")
                }
            }
            if etat != "skip" {
                let hints = velo ? T.cardioHints : T.feelHints
                FeelChips(feel: Binding(get: { feels[x] }, set: { v in feels[x] = v; sens = v.map { T.feelLabels[$0] + " · " + hints[$0] } }), hints: hints, ex: x)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 16).card()
    }

    private func resultat(_ etat: String) -> String {
        if etat != "ok" { return etat == "part" ? L("En partie") : L("Non fait") }
        guard let b = block, b.kind == .cardio else { return L("Toutes les séries faites") }
        return b.fractionne ? String(localized: "\(b.intervals) minutes fortes sur \(b.intervals)") : L("Vélo terminé")
    }

    /// Vélo : ce qu'affiche l'appareil, sous le ressenti
    private func chiffres(_ x: String, _ b: Block, _ d: Draft, _ fmt: String) -> some View {
        let partie = etat(x, d) == "part", prevues = Int(P.minutes(b))
        return VStack(alignment: .leading, spacing: 10) {
            Text("Tes chiffres, facultatif").font(.headline).foregroundStyle(T.ink).padding(.horizontal, 4).padding(.top, 4)
            CardioFields(data: $cardio, fractionne: b.fractionne, last: store.last(store.actual(x, d), fmt)?.entry,
                         arrete: partie ? prevues : nil, faite: partie ? nil : prevues,
                         estimation: Sante.enabled ? store.caloriesVelo(b.fractionne, cardio.mins.map(Double.init) ?? P.minutes(b)) : nil)
                .onAppear { if cardio.mins == nil { cardio.mins = propose(x, d).mins } }
        }
    }

    private func save(fmt: String) {
        var dd = store.draft(target.day, target.week)
        var results: [String] = []
        if aLaMain {
            if dd.started == nil { dd.started = Date() }
            // Gardée en partie, puis cochée : elle n'est plus à reprendre
            dd.gardees.removeAll { $0 == target.block }
        }
        for x in block?.ex ?? [] {
            let k = x + "|" + fmt
            let p = propose(x, dd)
            let s = states[x] ?? p.state
            let old = dd.res[k]
            dd.res[k] = ExRes(state: s, last: s == "part" ? (p.last ?? old?.last ?? [7, 6]) : nil, why: nil, feel: s == "skip" ? nil : feels[x])
            if block?.kind == .cardio && s != "skip" {
                // « Tout réussi » : la durée prévue
                var c = cardio
                if s == "ok" { c.mins = aLaMain ? block.map { Int(P.minutes($0)) } : nil }
                c.copyCardio(to: &dd.res[k]!)
            }
            results.append(s)
        }
        // Étape refaite : le nouveau résultat remplace l'ancien, sauf si aucune série n'a été faite
        if let a = dd.avant, a.block == target.block {
            if results.allSatisfy({ $0 == "skip" }) { for k in a.res.keys { dd.res[k] = nil }; dd = dd.rendue } else { dd.avant = nil }
        }
        var xp = 0
        let fast = block.map { Store.tooFast(dd.times, block: target.block, b: $0, fmt: fmt) } ?? true
        if !dd.rewarded.contains(target.block) && dd.rewarded.count < Rewards.maxPaidSteps && !fast && !store.xpCapped() {
            dd.rewarded.append(target.block)
            xp = Rewards.stepXP(results)
        }
        store.setDraft(dd, target.day, target.week)
        onDone(xp)
    }
}

/// La croix commune, seulement quand la fenêtre peut se fermer sans répondre
private struct CroixSi: ViewModifier {
    let oui: Bool
    let fermer: () -> Void
    func body(content: Content) -> some View { if oui { content.croix(fermer) } else { content } }
}

/// Les cinq ressentis sur une ligne ; le choix se remplit de sa couleur
struct FeelChips: View {
    @Binding var feel: Int?
    var hints = T.feelHints
    var ex = ""
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<5, id: \.self) { i in
                let on = feel == i
                Button { Haptics.tap(); feel = i } label: {
                    VStack(spacing: 6) {
                        if !on { Circle().fill(T.feelColors[i]).frame(width: 16, height: 16) }
                        Text(T.feelLabels[i]).font(.footnote.weight(.bold)).foregroundStyle(on ? .white : T.ink)
                            .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6)
                    }
                    .padding(.horizontal, 3)
                    .frame(maxWidth: .infinity, minHeight: 88)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(on ? T.feelColors[i] : Color(hex: 0xF1F1EE)))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(hints[i])
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier(ex.isEmpty ? "ressenti-\(i)" : "ressenti-\(ex)-\(i)")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}
