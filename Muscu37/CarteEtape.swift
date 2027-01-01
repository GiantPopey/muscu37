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
    @State private var depart = Date()
    private var index: Int { e.id }
    private var block: Block { e.block }
    private var day: Day { a.day }
    private var week: String { a.week }

    var body: some View {
        let fmt = e.fmt, d = a.draft
        let exs = block.ex.map { store.actual($0, d) }, m = Anatomy.muscles(exs)
        let familles = (Anatomy.families(m.primary) + (Anatomy.cardio(exs) ? [L("Cœur et poumons")] : [])).joined(separator: ", ").ifEmpty(L("Muscles de l'étape"))
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(block.ex.enumerated()), id: \.element) { n, x in
                let real = store.actual(x, d)
                let tempo: (() -> Void)? = fmt == "37" && Tempo.connu(real) ? { tempoDe = real } : nil
                let ligne = ExerciseLine(x: x, fmt: fmt, dayId: day.id, week: week, tour: (n, block.ex.count), etape: index, familles: familles, depart: depart,
                                         cible: block.kind == .classic ? "\(block.sets) × \(block.reps)" : nil,
                                         conseil: conseils.first { $0.ex == x && $0.fmt == fmt }, onResult: { onResult(x) }) { muscles = true }
                // Le coach tourne : il suit le numéro des étapes, on n'en retire pas
                Group {
                    if a.coach != nil { ligne } else {
                        Glissable(ouvert: Binding(get: { ouverte == x }, set: { ouverte = $0 ? x : nil }), tempo: tempo, retirer: { retrait = x }) { ligne }
                    }
                }
                .transition(ouverte == x ? .move(edge: .leading).combined(with: .opacity) : .opacity)
            }
            // Séance pas commencée : « Démarrer », en haut, lance déjà la première étape
            if a.ouverte || a.prochaine != index { BoutonEtape(e: e, a: a, id: "coach-\(index)", liste: true, action: lancer).padding(.top, 6) }
        }
        .padding(.horizontal, 14).padding(.bottom, 14)
        .sheet(isPresented: $muscles) {
            MusclesDetailSheet(title: L("Muscles de l'étape"), primary: m.primary, support: m.support, cardio: Anatomy.cardio(exs)).environment(store)
        }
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

/// Lancer, reprendre ou refaire une étape
struct BoutonEtape: View {
    let e: EtapeVue
    let a: Accueil
    let id: String
    /// Dans la liste, le rouge reste au bouton du haut
    var liste = false
    let action: () -> Void

    var body: some View {
        let faite = e.finie && !e.reprenable, ailleurs = a.coach != nil && a.coach != e.id
        let titre: String = e.etat == .enCours ? L("Reprendre")
            : e.reprenable ? (e.total > 0 ? String(localized: "Reprendre à la série \(e.faites + 1)") : L("Reprendre"))
            : faite ? String(localized: "Refaire l'étape \(e.id + 1)")
            : liste ? L("Commencer ici")
            : a.ouverte || a.prochaine != e.id ? String(localized: "Démarrer l'étape \(e.id + 1)") : L("Démarrer")
        let b = Button(action: action) {
            HStack(spacing: 9) {
                if faite { Image(systemName: "arrow.clockwise") }
                Text(titre).lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 8)
        }
        .accessibilityIdentifier(id)
        // Noir : l'étape n'est pas celle qui attend
        if faite { b.buttonStyle(SecondaryButton()) } else { b.buttonStyle(PrimaryButton(color: liste || ailleurs || e.etat == .nonFaite ? T.ink : T.accent)) }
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
    let etape: Int
    /// Muscles principaux de l'étape
    let familles: String
    let depart: Date
    /// « 3 × 12-15 », quand le format ne le dit pas
    let cible: String?
    let conseil: Advice?
    let onResult: () -> Void
    /// Le dessin ouvre les muscles de l'étape
    let onMuscles: () -> Void
    private static let duree = Pose.cycle * 2
    private var key: String { x + "|" + fmt }
    private var missingId: String { dayId + "|" + week + "|" + key }
    private var cardio: Bool { fmt.hasPrefix("cardio") }

    var body: some View {
        let d = store.draft(dayId, week)
        let real = store.actual(x, d)
        let r = d.res[key]
        let missing = ui.missingKg.contains(missingId)
        HStack(alignment: .top, spacing: 12) {
            Group {
                if ExerciseAnimation.available(real) {
                    TimelineView(.periodic(from: depart, by: Self.duree)) { tl in
                        let actif = Int((tl.date.timeIntervalSince(depart) + 0.05) / Self.duree) % max(tour.sur, 1) == tour.n
                        ExerciseAnimation(ex: real, paused: !actif, period: Pose.cycle, origin: actif ? depart : .distantFuture)
                    }
                }
                else { Image(systemName: P.icon(real)).font(.title2).foregroundStyle(T.accent) }
            }
            .frame(width: 52, height: 62).contentShape(Rectangle()).onTapGesture(perform: onMuscles)
            // Un seul bouton par étape pour VoiceOver : la planche est la même
            .accessibilityElement(children: .ignore).accessibilityLabel(familles).accessibilityHint(Text("Affiche ses muscles"))
            .accessibilityAddTraits(.isButton).accessibilityAction { onMuscles() }.accessibilityIdentifier("muscles-etape-\(etape)").accessibilityHidden(tour.n > 0)
            VStack(alignment: .leading, spacing: 3) {
                let n = note(r, last: store.last(real, fmt), swapped: real != x)
                if missing { Text("Indique la charge pour lancer le coach").font(.footnote.weight(.bold)).foregroundStyle(T.accent) }
                else if !n.isEmpty { Text(n).font(.footnote).foregroundStyle(r?.state == "part" ? T.part : T.sub).lineLimit(2) }
                HStack(spacing: 6) {
                    // Cardio et poids du corps : pas de charge
                    if !cardio, !Store.bodyweight.contains(real) {
                        ChargeCapsule(x: x, fmt: fmt, day: dayId, week: week, fond: missing ? T.card : T.bg, serree: true)
                            .overlay(Capsule().strokeBorder(T.accent, lineWidth: missing ? 2.5 : 0))
                    }
                    Spacer(minLength: 0)
                    Button(action: onResult) {
                        if let e = r?.state { ResultDot(state: e).padding(.horizontal, 8).frame(minHeight: 44).contentShape(Rectangle()) } else {
                            Text("Noter").font(.footnote.weight(.bold)).foregroundStyle(T.ink).fixedSize()
                                .padding(.horizontal, 13).frame(height: 30).background(Capsule().fill(T.bg))
                                .frame(minHeight: 44).contentShape(Rectangle())
                        }
                    }
                    .buttonStyle(Nu())
                    .accessibilityLabel("Résultat de \(P.name(real))")
                    .accessibilityIdentifier("resultat-\(x)")
                }
                // Conseil de charge : un toucher l'applique ; la raison reste dans « Charges à revoir »
                if let c = conseil {
                    BoutonConseil(conseil: c, id: "conseil-\(x)") { Haptics.tap(); withAnimation(.snappy) { store.charge(c.ex, c.fmt, dayId, week).wrappedValue = c.to } }
                }
            }
        }
        .padding(.vertical, 4)
        .onChange(of: d.kg[key]) { _, v in if v != nil { ui.missingKg.remove(missingId) } }
    }

    private func note(_ r: ExRes?, last: (entry: Entry, date: String)?, swapped: Bool) -> String {
        var s: String
        switch r?.state {
        case "ok": s = cardio ? r.map { Self.cardioNote($0) } ?? L("Fait") : L("Toutes les séries réussies")
        case "part" where cardio && r?.mins != nil: s = L("En partie") + " · " + (r.map { Self.cardioNote($0) } ?? "")
        case "part": s = L("En partie") + (r?.last.map { " · " + $0.map(String.init).joined(separator: " / ") } ?? "") + (r?.why.map { " · " + L($0).lowercased() } ?? "")
        case "skip": s = L("Non fait") + (r?.why.map { " · " + L($0).lowercased() } ?? "")
        default:
            if let last, !cardio { s = Store.bodyweight.contains(last.entry.ex) ? "" : String(localized: "Dernière fois \(nf(last.entry.kg)) kg") }
            else if cardio { s = "" }
            else if P.defaults[x] != nil { s = L("Charge de départ, à ajuster") }
            else { s = L("Pas encore de charge notée") }
        }
        return [r == nil ? cible ?? "" : "", swapped ? String(localized: "Remplace \(P.name(x))") : "", s, !cardio && P.unCote(x) && r == nil ? L("1 côté à la fois") : ""]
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
        Group {
            if let state { RondEtat(etat: RondEtat.resultat(state), cote: 30) } else { Circle().strokeBorder(Color(hex: 0xCFCFCA), lineWidth: 2) }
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
