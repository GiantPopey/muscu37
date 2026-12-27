import SwiftUI

/// Une étape dépliée dans la liste : muscles, charges, résultats, tempo, retirer un exercice, bouton du coach
struct DetailEtape: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    let e: EtapeVue
    let a: Accueil
    let conseils: [Advice]
    let lancer: () -> Void
    let onResult: (String) -> Void
    @State private var muscles = false
    /// Rangée ouverte par un glissement (une seule à la fois)
    @State private var ouverte: String?
    @State private var retrait: String?
    @State private var tempoDe: String?
    @State private var remettre = false
    @State private var depart = Date()
    private var index: Int { e.id }
    private var block: Block { e.block }
    private var day: Day { a.day }
    private var week: String { a.week }

    var body: some View {
        let fmt = e.fmt, d = a.draft
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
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
                        .frame(minHeight: 32).contentShape(Rectangle())
                    }
                    .foregroundStyle(T.accent)
                    .accessibilityIdentifier("muscles-etape-\(index)")
                    .sheet(isPresented: $muscles) {
                        MusclesDetailSheet(title: L("Muscles de l'étape"), subtitle: P.stepTitle(block, index: index),
                                           primary: m.primary, support: m.support, cardio: Anatomy.cardio(exs))
                        .environment(store)
                    }
                }
                Spacer(minLength: 0)
                if block.base != nil {
                    // Étape modifiée pour cette séance : toucher la pastille la remet comme au programme
                    Button { remettre = true } label: {
                        Text("Modifiée aujourd'hui").font(.caption2.bold()).foregroundStyle(T.accent)
                            .padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(T.accentSoft))
                    }
                    .disabled(a.coach != nil).accessibilityIdentifier("modifiee-\(index)")
                }
            }
            ForEach(Array(block.ex.enumerated()), id: \.element) { n, x in
                let real = store.actual(x, d)
                let tempo: (() -> Void)? = fmt == "37" && Tempo.connu(real) ? { tempoDe = real } : nil
                let ligne = ExerciseLine(x: x, fmt: fmt, dayId: day.id, week: week, tour: (n, block.ex.count), depart: depart,
                                         conseil: conseils.first { $0.ex == x && $0.fmt == fmt }, onResult: { onResult(x) })
                // Le coach tourne : il suit le numéro des étapes, on n'en retire pas
                Group {
                    if a.coach != nil { ligne } else {
                        Glissable(ouvert: Binding(get: { ouverte == x }, set: { ouverte = $0 ? x : nil }), tempo: tempo, retirer: { retrait = x }) { ligne }
                    }
                }
                .transition(ouverte == x ? .move(edge: .leading).combined(with: .opacity) : .opacity)
            }
            Text(P.subtitle(block, fmt: fmt)).font(.caption).foregroundStyle(T.sub)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 6)
                .accessibilityIdentifier("detail-\(index)")
            BoutonEtape(e: e, a: a, id: "coach-\(index)", action: lancer)
        }
        .padding(.horizontal, 12).padding(.bottom, 14)
        .confirmationDialog(retrait.map { String(localized: "Retirer « \(P.name(store.actual($0, d))) »") } ?? "",
                            isPresented: Binding(get: { retrait != nil }, set: { if !$0 { retrait = nil; ouverte = nil } }), titleVisibility: .visible) {
            Button("Pour la séance d'aujourd'hui seulement") { retirer(aujourdhui: true) }
            // Exercice ajouté pour aujourd'hui seulement : pas dans le programme, une seule proposition
            if !(retrait.map { Edition.duJourSeulement($0, block, day.plan) } ?? false) {
                Button("Retirer du programme", role: .destructive) { retirer(aujourdhui: false) }
            }
            Button("Annuler", role: .cancel) { retrait = nil; ouverte = nil }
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
        ui.annulable(L("Exercice retiré"), store) {
            withAnimation(.snappy) {
                ouverte = nil
                store.editer(day.id, week: week) { p, date in Edition.retirer(x, de: block.id, &p, jour: aujourdhui ? date : nil) }
            }
        }
    }
}

/// Lancer, reprendre ou refaire une étape : le même bouton dans la liste et en plein écran
struct BoutonEtape: View {
    let e: EtapeVue
    let a: Accueil
    let id: String
    let action: () -> Void

    var body: some View {
        let faite = e.finie && !e.reprenable, ailleurs = a.coach != nil && a.coach != e.id
        let (titre, icone): (String, String) = e.etat == .enCours ? (L("Reprendre"), "play.fill")
            : e.reprenable ? (e.total > 0 ? String(localized: "Reprendre à la série \(e.faites + 1)") : L("Reprendre"), "play.fill")
            : faite ? (String(localized: "Refaire l'étape \(e.id + 1)"), "arrow.clockwise")
            : a.ouverte || a.prochaine != e.id ? (String(localized: "Démarrer l'étape \(e.id + 1)"), "play.fill") : (L("Démarrer"), "play.fill")
        let b = Button(action: action) { Label(titre, systemImage: icone).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 8) }
            .accessibilityIdentifier(id)
        // Contour : l'étape n'est pas celle qui attend
        if faite || ailleurs || e.etat == .nonFaite { b.buttonStyle(OutlineButton()) } else { b.buttonStyle(PrimaryButton()) }
    }
}

/// Un exercice de l'étape dépliée : son dessin, ce qui est noté, sa charge et son résultat
struct ExerciseLine: View {
    @Environment(Store.self) private var store
    @Environment(UIState.self) private var ui
    let x: String
    let fmt: String
    let dayId: String
    let week: String
    /// Place de l'exercice dans l'étape : les dessins bougent l'un après l'autre
    let tour: (n: Int, sur: Int)
    let depart: Date
    let conseil: Advice?
    let onResult: () -> Void
    private static let duree = Pose.cycle * 2
    private var key: String { x + "|" + fmt }
    private var missingId: String { dayId + "|" + week + "|" + key }
    private var cardio: Bool { fmt.hasPrefix("cardio") }

    var body: some View {
        let d = store.draft(dayId, week)
        let real = store.actual(x, d)
        let r = d.res[key]
        let missing = ui.missingKg.contains(missingId)
        HStack(spacing: 10) {
            Group {
                if ExerciseAnimation.available(real) {
                    TimelineView(.periodic(from: depart, by: Self.duree)) { tl in
                        let actif = Int((tl.date.timeIntervalSince(depart) + 0.05) / Self.duree) % max(tour.sur, 1) == tour.n
                        ExerciseAnimation(ex: real, paused: !actif, period: Pose.cycle, origin: actif ? depart : .distantFuture)
                    }
                }
                else { Image(systemName: P.icon(real)).font(.title2).foregroundStyle(T.accent) }
            }
            .frame(width: 58, height: 62).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                let n = note(r, last: store.last(real, fmt), swapped: real != x)
                if !n.isEmpty { Text(n).font(.caption).foregroundStyle(r?.state == "part" ? T.part : T.sub).lineLimit(2) }
                HStack(spacing: 6) {
                    // Cardio et poids du corps : pas de charge
                    if !cardio, !Store.bodyweight.contains(real) {
                        ChargeCapsule(x: x, fmt: fmt, day: dayId, week: week, fond: T.bg, serree: true)
                            .overlay(Capsule().strokeBorder(T.accent, lineWidth: missing ? 2.5 : 0))
                    }
                    Spacer(minLength: 0)
                    Button(action: onResult) {
                        if let e = r?.state { ResultDot(state: e).padding(.horizontal, 8).frame(minHeight: 44).contentShape(Rectangle()) } else {
                            Text("Noter").font(.footnote.weight(.bold)).foregroundStyle(T.sub).fixedSize()
                                .padding(.horizontal, 12).frame(height: 32).overlay(Capsule().strokeBorder(Color(hex: 0xD0D0CB), lineWidth: 1.5))
                                .frame(minHeight: 44).contentShape(Rectangle())
                        }
                    }
                    .buttonStyle(Nu())
                    .accessibilityLabel("Résultat de \(P.name(real))")
                    .accessibilityIdentifier("resultat-\(x)")
                }
                // Conseil de charge : un toucher l'applique ; la raison reste dans « Charges à revoir »
                if let c = conseil {
                    Button { Haptics.tap(); withAnimation(.snappy) { store.charge(c.ex, c.fmt, dayId, week).wrappedValue = c.to } } label: {
                        Label("Passer à \(nf(c.to)) kg ?", systemImage: c.to >= c.from ? "arrow.up" : "arrow.down").labelStyle(.titleAndIcon)
                            .font(.footnote.weight(.semibold)).foregroundStyle(T.accent)
                            .padding(.horizontal, 12).padding(.vertical, 7).background(T.accentSoft, in: Capsule())
                            .contentShape(Rectangle().inset(by: -7))
                    }
                    .buttonStyle(Nu())
                    .accessibilityIdentifier("conseil-\(x)")
                }
                if missing { Text("Indique la charge pour lancer le coach").font(.caption2.weight(.bold)).foregroundStyle(T.accent) }
            }
        }
        .padding(.vertical, 6)
        .onChange(of: d.kg[key]) { _, v in if v != nil { ui.missingKg.remove(missingId) } }
    }

    private func note(_ r: ExRes?, last: (entry: Entry, date: String)?, swapped: Bool) -> String {
        var s: String
        switch r?.state {
        case "ok": s = cardio ? r.map { Self.cardioNote($0) } ?? L("Fait") : L("Toutes les séries réussies")
        case "part" where cardio && r?.mins != nil: s = L("En partie") + " · " + (r.map { Self.cardioNote($0) } ?? "")
        case "part": s = L("En partie") + (r?.last.map { " · " + $0.map(String.init).joined(separator: " / ") } ?? "")
        case "skip": s = L("Non fait") + (r?.why.map { " · " + L($0).lowercased() } ?? "")
        default:
            // La dernière charge est déjà dans la capsule
            if cardio || last != nil { s = "" }
            else if P.defaults[x] != nil { s = L("Charge de départ, à ajuster") }
            else { s = L("Pas encore de charge notée") }
        }
        return [swapped ? String(localized: "Remplace \(P.name(x))") : "", s, !cardio && P.unCote(x) && r == nil ? L("1 côté à la fois") : ""]
            .filter { !$0.isEmpty }.joined(separator: " · ")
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
