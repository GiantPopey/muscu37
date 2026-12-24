import SwiftUI

/// Une étape : en-tête avec statut calculé, exercices, bouton du coach.
struct StepCard: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    let index: Int
    let block: Block
    let day: Day
    let week: String
    /// Séance déjà enregistrée : ses résultats et ses charges, en lecture seule (toucher une ligne ouvre la modification)
    var saved: Draft? = nil
    let onResult: (String) -> Void
    @State private var muscles = false
    /// Rangée ouverte par un glissement (une seule à la fois)
    @State private var ouverte: String?
    @State private var retrait: String?
    @State private var tempoDe: String?
    @State private var remettre = false

    var body: some View {
        let fmt = P.fmt(block, upper: day.upper, week: week)
        let d = saved ?? store.draft(day.id, week)
        let res = block.ex.map { d.res[$0 + "|" + fmt]?.state }
        let done = !res.isEmpty && res.allSatisfy { $0 != nil }
        let skipped = res.filter { $0 == "skip" }.count
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(P.stepTitle(block, index: index)).sectionLabel()
                if block.base != nil {
                    // Étape modifiée pour cette séance : toucher la pastille la remet comme au programme
                    Button { remettre = true } label: {
                        Text("Modifiée aujourd'hui").font(.caption2.bold()).foregroundStyle(T.accent)
                            .padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(T.accentSoft))
                    }
                    .accessibilityIdentifier("modifiee-\(index)")
                }
                Spacer()
                status(done: done, skipped: skipped, all: res.count, part: res.contains("part") || (saved == nil && d.gardees.contains(index)))
            }
            // Muscles principaux de l'étape, d'un coup d'œil avant le coach ; toucher : la planche de l'étape
            let exs = block.ex.map { store.actual($0, d) }
            let m = Anatomy.muscles(exs)
            let fam = Anatomy.families(m.primary) + (Anatomy.cardio(exs) ? [L("Cœur et poumons")] : [])
            if !fam.isEmpty {
                Button { muscles = true } label: {
                    HStack(spacing: 6) {
                        Circle().fill(T.accent).frame(width: 6, height: 6)
                        Text(fam.joined(separator: " · ")).font(.caption.weight(.bold)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
                .foregroundStyle(T.accent)
                .accessibilityIdentifier("muscles-etape-\(index)")
                .sheet(isPresented: $muscles) {
                    MusclesDetailSheet(title: L("Muscles de l'étape"), subtitle: P.stepTitle(block, index: index),
                                       primary: m.primary, support: m.support, cardio: Anatomy.cardio(exs))
                    .environment(store)
                }
            }
            VStack(spacing: 0) {
                ForEach(block.ex, id: \.self) { x in
                    let real = store.actual(x, d)
                    let tempo: (() -> Void)? = fmt == "37" && Tempo.connu(real) ? { tempoDe = real } : nil
                    if saved != nil {
                        ExerciseLine(x: x, fmt: fmt, dayId: day.id, week: week, saved: saved, onResult: { onResult(x) })
                    } else {
                    Glissable(ouvert: Binding(get: { ouverte == x }, set: { ouverte = $0 ? x : nil }), haut: x == block.ex.first,
                              tempo: tempo,
                              retirer: { retrait = x }) {
                        ExerciseLine(x: x, fmt: fmt, dayId: day.id, week: week, onResult: { onResult(x) })
                    }
                    }
                    if x != block.ex.last { Divider().padding(.leading, 56) }
                }
                // Étape gardée en partie : on peut la reprendre où elle s'est arrêtée
                if saved == nil && (!done || d.gardees.contains(index)) {
                    Button {
                        launchCoach(store: store, ui: ui, day: day, week: week, block: index)
                    } label: {
                        Label("Lancer le coach", systemImage: "play.fill").font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .foregroundStyle(T.accent)
                    .accessibilityIdentifier("coach-\(index)")
                    .padding(.top, 4)
                }
                Text(P.subtitle(block, fmt: fmt)).font(.caption).foregroundStyle(T.sub)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 2)
            }
            .padding(12)
            .card()
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .confirmationDialog(retrait.map { String(localized: "Retirer « \(P.name(store.actual($0, d))) »") } ?? "",
                            isPresented: Binding(get: { retrait != nil }, set: { if !$0 { retrait = nil } }), titleVisibility: .visible) {
            Button("Pour la séance d'aujourd'hui seulement") { retirer(aujourdhui: true) }
            // Exercice ajouté pour aujourd'hui seulement : pas dans le programme, une seule proposition
            if !(retrait.map { Edition.duJourSeulement($0, block, day.plan) } ?? false) {
                Button("Retirer du programme", role: .destructive) { retirer(aujourdhui: false) }
            }
            Button("Annuler", role: .cancel) { retrait = nil }
        } message: {
            let autre = block.ex.first { $0 != retrait }.map { P.name(store.actual($0, d)) }
            Text(autre.map { String(localized: "L'étape \(index + 1) garde \($0) seul.") } ?? String(localized: "L'étape \(index + 1) disparaît."))
        }
        .alert(String(localized: "Réinitialiser le tempo de \(P.name(tempoDe ?? block.ex[0])) ?"),
               isPresented: Binding(get: { tempoDe != nil }, set: { if !$0 { tempoDe = nil } })) {
            Button("Réinitialiser", role: .destructive) { if let x = tempoDe { Tempo.reinitialiser(x) }; tempoDe = nil }
            Button("Annuler", role: .cancel) { tempoDe = nil }
        } message: {
            Text(String(localized: "Il repart de \(nf(Tempo.depart(tempoDe ?? block.ex[0]))) s par répétition. Les autres exercices ne changent pas."))
        }
        .alert("Remettre l'étape comme au programme ?", isPresented: $remettre) {
            Button("Remettre") { store.editer(day.id, week: week) { p, _ in Edition.remettre(block.id, &p) } }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Les changements faits pour cette séance sont annulés.")
        }
    }

    private func retirer(aujourdhui: Bool) {
        guard let x = retrait else { return }
        retrait = nil
        store.editer(day.id, week: week) { p, date in Edition.retirer(x, de: block.id, &p, jour: aujourdhui ? date : nil) }
    }

    private func status(done: Bool, skipped: Int, all: Int, part: Bool) -> some View {
        let (text, fg, bg): (String, Color, Color) = !done
            ? (L("À faire"), T.sub, T.skipSoft)
            : part ? (L("En partie"), T.part, T.partSoft)
            : (skipped == 0 ? (L("Validé"), T.ok, T.okSoft)
               : (skipped == all ? (L("Non fait"), T.sub, T.skipSoft) : (String(localized: "Terminé · \(skipped) non fait"), T.part, T.partSoft)))
        return Text(text).font(.caption.weight(.heavy)).foregroundStyle(fg)
            .padding(.horizontal, 9).padding(.vertical, 3)
            .background(Capsule().fill(bg))
    }
}

/// Glisser une rangée vers la gauche : « Tempo » (exercice en 3/7 déjà mesuré) et « Retirer »
struct Glissable<Content: View>: View {
    @Binding var ouvert: Bool
    /// Première rangée de la carte : les boutons montent jusqu'au bord de la carte
    let haut: Bool
    let tempo: (() -> Void)?
    let retirer: () -> Void
    let content: Content
    @GestureState private var drag: CGFloat = 0

    init(ouvert: Binding<Bool>, haut: Bool = false, tempo: (() -> Void)?, retirer: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        _ouvert = ouvert; self.haut = haut; self.tempo = tempo; self.retirer = retirer; self.content = content()
    }

    private var largeur: CGFloat { tempo == nil ? 74 : 148 }

    var body: some View {
        let x = min(0, max(-largeur - 24, (ouvert ? -largeur : 0) + drag))
        content
            .padding(.horizontal, 12).padding(.top, haut ? 12 : 0)
            .background(T.card)
            .offset(x: x)
            .background(alignment: .trailing) {
                HStack(spacing: 0) {
                    if let tempo { action(L("Tempo"), "arrow.counterclockwise", Color(hex: 0x8E8E93), "glisser-tempo") { ouvert = false; tempo() } }
                    action(L("Retirer"), "trash.fill", T.accent, "glisser-retirer") { ouvert = false; retirer() }
                }
                .opacity(x < 0 ? 1 : 0)
            }
            .padding(.horizontal, -12).padding(.top, haut ? -12 : 0)
            // Le défilement vertical garde la main : seul un geste surtout horizontal ouvre la rangée
            .simultaneousGesture(DragGesture(minimumDistance: 20)
                .updating($drag) { v, st, _ in if abs(v.translation.width) > abs(v.translation.height) * 1.5 { st = v.translation.width } }
                .onEnded { v in
                    guard abs(v.translation.width) > abs(v.translation.height) * 1.5 else { return }
                    withAnimation(.snappy) { ouvert = (ouvert ? -largeur : 0) + v.translation.width < -largeur / 2 }
                })
            .accessibilityAction(named: Text("Retirer")) { retirer() }
    }

    private func action(_ t: String, _ icon: String, _ c: Color, _ id: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.title3.weight(.semibold))
                Text(t).font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(.white).frame(width: 74).frame(maxHeight: .infinity).background(c)
        }
        .accessibilityIdentifier(id)
    }
}

struct ExerciseLine: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    let x: String
    let fmt: String
    let dayId: String
    let week: String
    var saved: Draft? = nil
    let onResult: () -> Void
    private var key: String { x + "|" + fmt }
    private var missingId: String { dayId + "|" + week + "|" + key }
    private var cardio: Bool { fmt.hasPrefix("cardio") }

    var body: some View {
        let d = saved ?? store.draft(dayId, week)
        let real = store.actual(x, d)
        let last = store.last(real, fmt)
        let r = d.res[key]
        let kg = Binding<Double?>(
            get: { d.kg[key] ?? store.startKg(real, fmt) },
            set: { v in
                var dd = store.draft(dayId, week)
                dd.kg[key] = v.flatMap { Store.clampKg($0) }
                store.setDraft(dd, dayId, week)
                if dd.kg[key] != nil { ui.missingKg.remove(missingId) }
            })
        let missing = ui.missingKg.contains(missingId)
        HStack(spacing: 12) {
            Button(action: onResult) { ResultDot(state: r?.state) }
                .accessibilityLabel("Résultat de \(P.name(real))")
                .accessibilityIdentifier("resultat-\(x)")
            Image(systemName: P.icon(real)).font(.title3).foregroundStyle(T.accent).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(P.name(real, fmt: fmt)).font(.subheadline.weight(.bold)).foregroundStyle(r?.state == "skip" ? T.sub : T.ink)
                let n = note(r, last: last, swapped: real != x)
                if !n.isEmpty {
                    Text(n).font(.caption).foregroundStyle(r?.state == "part" ? T.part : T.sub).lineLimit(3)
                }
            }
            Spacer(minLength: 4)
            // Cardio : pas de charge ; calories et résistance se notent en fin d'étape
            if !cardio {
            if saved != nil {
                Text(kg.wrappedValue.map { nf($0) } ?? "–").font(.body.monospacedDigit().weight(.semibold))
                    .frame(width: 58, alignment: .trailing)
                    .padding(6).background(RoundedRectangle(cornerRadius: 8).fill(T.bg))
            } else {
            TextField("kg", value: kg, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.body.monospacedDigit().weight(.semibold))
                .frame(width: 58)
                .padding(.vertical, 6).padding(.horizontal, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(missing ? T.accentSoft : T.bg))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(T.accent, lineWidth: missing ? 2.5 : 0))
                .accessibilityLabel(missing ? Text("Charge à renseigner pour \(P.name(real))") : Text("Charge de \(P.name(real))"))
                .accessibilityIdentifier("kg-\(x)")
            }
            Text("kg").font(.caption).foregroundStyle(missing ? T.accent : T.sub)
            }
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottomTrailing) {
            if missing {
                Text("Indique la charge pour lancer le coach").font(.caption2.weight(.bold)).foregroundStyle(T.accent)
                    .offset(y: 6)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { if saved != nil { onResult() } }
        .id(missingId)
    }

    private func note(_ r: ExRes?, last: (entry: Entry, date: String)?, swapped: Bool) -> String {
        var s: String
        switch r?.state {
        case "ok": s = cardio ? r.map { Self.cardioNote($0) } ?? L("Fait") : L("Toutes les séries réussies")
        case "part" where cardio && r?.mins != nil: s = L("En partie") + " · " + (r.map { Self.cardioNote($0) } ?? "")
        case "part": s = L("En partie") + (r?.last.map { " · " + $0.map(String.init).joined(separator: " / ") } ?? "")
        case "skip": s = L("Non fait") + (r?.why.map { " · " + L($0).lowercased() } ?? "")
        default:
            if cardio { s = last.map { Self.cardioNote($0.entry) + " · " + D.label($0.date) } ?? "" }
            else if let l = last { s = String(localized: "Dernière fois (\(D.label(l.date))) : \(nf(l.entry.kg)) kg") }
            else if P.defaults[x] != nil { s = L("Charge de départ, à ajuster") }
            else { s = L("Pas encore de charge notée") }
        }
        if swapped { s = String(localized: "Remplace \(P.name(x)) · ") + s }
        if cardio { return s }
        if P.unCote(x) && r == nil { s += L(" · 1 côté à la fois") }
        return s
    }
}

extension ExerciseLine {
    /// « 25 min · 7,5 km · Résistance 8 / 4 · 250 kcal », ou « 20 min » si rien n'a été noté
    static func cardioNote(_ e: some CardioData) -> String {
        var p: [String] = e.mins.map { ["\($0) min"] } ?? []
        if let k = e.km { p.append(nf(k) + " km") }
        if let r = e.resist, !r.isEmpty { p.append(String(localized: "Résistance \(r.map(String.init).joined(separator: " / "))")) }
        if let k = e.kcal { p.append("\(k) kcal") }
        return p.isEmpty ? L("Fait") : p.joined(separator: " · ")
    }
}

struct ResultDot: View {
    var state: String?
    /// Onde qui s'échappe du rond quand l'exercice vient d'être validé
    @State private var wave = false
    var body: some View {
        let (bg, border, icon, fg): (Color, Color, String, Color) = {
            switch state {
            case "ok": return (T.ok, T.ok, "checkmark", .white)
            case "part": return (T.partSoft, Color(hex: 0xC98A00), "minus", T.part)
            case "skip": return (T.skipSoft, T.skipSoft, "xmark", T.sub)
            default: return (.white, Color(hex: 0xCFCFCA), "", .clear)
            }
        }()
        return ZStack {
            Circle().fill(bg)
            Circle().strokeBorder(border, lineWidth: 2)
            if !icon.isEmpty { Image(systemName: icon).font(.system(size: 13, weight: .heavy)).foregroundStyle(fg) }
        }
        .frame(width: 30, height: 30)
        .background {
            Circle().strokeBorder(T.ok, lineWidth: 3)
                .scaleEffect(wave ? 2.1 : 1).opacity(wave ? 0 : 0.8)
                .opacity(wave || state != nil ? 1 : 0)
                .allowsHitTesting(false)
        }
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .onChange(of: state) { old, new in
            guard new != nil, new != old else { return }
            wave = false
            withAnimation(.easeOut(duration: 0.7)) { wave = true }
        }
    }
}
