import SwiftUI

/// Modifier une séance déjà enregistrée (aujourd'hui ou passée). Rien n'est écrit avant « Enregistrer ».
/// Les étapes du programme restent les mêmes ; on peut changer un résultat, une charge, un ressenti,
/// décocher un exercice, cocher un exercice oublié ou en ajouter un en plus (sans XP).
struct LogEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var log: LogItem
    private let depart: LogItem
    /// Exercice à ouvrir tout de suite (vélo sans minutes, depuis « Cardio »)
    private let corriger: Int?
    @State private var editing: Correction?
    /// Étape choisie pour un exercice en plus, puis l'exercice choisi, ouvert une fois la bibliothèque fermée
    @State private var addTo: Int?
    @State private var choisi: Correction?
    @State private var confirmDelete = false
    @State private var demande = false

    /// Exercice à corriger ; sans place : pas encore dans la séance
    struct Correction: Identifiable { let id = UUID(); var place: Int?; var entry: Entry }

    init(log: LogItem, corriger: Int? = nil) {
        _log = State(initialValue: log)
        depart = log
        self.corriger = corriger
    }

    private var day: Day { P.day(log.day) }
    private var blocks: [Block] { day.blocks(log.week, on: log.date) }

    var body: some View {
        NavigationStack {
            List {
                if let w = log.warm { Label("Échauffement · \(w / 60) min", systemImage: "figure.walk").foregroundStyle(T.ink) }
                ForEach(Array(blocks.enumerated()), id: \.offset) { i, b in etape(i, b) }
                // Étapes qui ne sont plus au programme (ajoutées pour cette séance seulement, ou supprimées depuis)
                let orphans = log.entries.indices.filter { (log.entries[$0].step ?? 999) >= blocks.count }
                if !orphans.isEmpty {
                    Section { ForEach(orphans, id: \.self) { k in row(k) } } header: { Text("Autres étapes").sectionLabel() }
                }
                Section {
                    Button("Supprimer la séance", role: .destructive) { confirmDelete = true }
                        .font(.body.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(T.accent)
                } footer: {
                    HStack(spacing: 2) {
                        Text("XP d'une séance corrigée")
                        Info("XP d'une séance corrigée", "Une séance enregistrée garde au plus l'XP qu'elle avait : décocher en retire, cocher ou corriger n'en ajoute pas. (Avant l'enregistrement, le rattrapage proposé au retour en rapporte encore.) Un exercice ajouté en plus compte dans l'historique et les charges, sans XP.")
                    }
                    .frame(maxWidth: .infinity)
                }
                .listRowBackground(Color.clear)
            }
            .listStyle(.insetGrouped).listSectionSpacing(14)
            .pageProgres(day.titleL)
            .safeAreaInset(edge: .bottom, spacing: 0) { ajouter }
            .toolbar {
                // Sur deux lignes : la date tient entre les deux boutons
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text(day.titleL).font(.headline)
                        Text(JourTexte.long(D.date(log.date))).font(.caption).foregroundStyle(T.sub)
                    }
                }
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { quitter() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        if log.entries.isEmpty { confirmDelete = true } else { store.updateLog(log); Haptics.success(); dismiss() }
                    }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("enregistrer-seance")
                }
            }
            .sansPerdre(log != depart, demande: $demande)
            .sheet(item: $editing) { c in correction(c) }
            .sheet(isPresented: Binding(get: { addTo != nil }, set: { if !$0 { addTo = nil } }), onDismiss: { editing = choisi; choisi = nil }) {
                ExerciseLibrary(title: L("Ajouter à cette étape")) { x in
                    guard let i = addTo, i < blocks.count else { return }
                    var e = nouveau(x, i)
                    e.extra = true
                    choisi = Correction(entry: e)
                    addTo = nil
                }
                .environment(store)
            }
            .alert("Supprimer cette séance ?", isPresented: $confirmDelete) {
                Button("Supprimer", role: .destructive) { store.deleteLog(log.id); Haptics.success(); dismiss() }
                Button("Annuler", role: .cancel) {}
            } message: {
                Text("L'XP gagnée avec cette séance sera retirée.")
            }
            .task {
                guard let k = corriger, log.entries.indices.contains(k) else { return }
                // Une feuille ne s'ouvre pas pendant qu'une autre monte
                try? await Task.sleep(for: .seconds(0.6))
                if editing == nil { editing = Correction(place: k, entry: log.entries[k]) }
            }
        }
    }

    private func quitter() { if log != depart { demande = true } else { dismiss() } }

    private func nouveau(_ x: String, _ i: Int) -> Entry {
        let f = P.fmt(blocks[i], upper: day.upper, week: log.week)
        return Entry(ex: x, fmt: f, kg: store.startKg(x, f) ?? 0, ok: true, step: i, res: "ok")
    }

    private func etape(_ i: Int, _ b: Block) -> some View {
        Section {
            // Exercices notés (y compris un remplaçant), puis ceux ajoutés en plus
            ForEach(log.entries.indices.filter { log.entries[$0].step == i }, id: \.self) { k in row(k) }
            // Exercices prévus mais pas notés : on peut les cocher
            ForEach(missing(b, step: i), id: \.self) { x in
                Button { editing = Correction(entry: nouveau(x, i)) } label: {
                    HStack(spacing: 12) {
                        Text(P.name(x)).font(.callout.weight(.semibold)).foregroundStyle(T.sub)
                        Spacer()
                        Text("Cocher").font(.footnote.weight(.bold)).foregroundStyle(T.ink)
                        Circle().strokeBorder(Color(hex: 0xCFCFCA), lineWidth: 2).frame(width: 26, height: 26)
                    }
                    .frame(minHeight: 46).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        } header: { Text(P.stepTitle(b, index: i)).sectionLabel() }
    }

    /// Exercices prévus de l'étape sans résultat noté (un remplaçant compte pour un exercice prévu)
    private func missing(_ b: Block, step i: Int) -> [String] {
        let noted = log.entries.filter { $0.step == i && $0.extra != true }
        let swaps = noted.filter { !b.ex.contains($0.ex) }.count
        return Array(b.ex.filter { x in !noted.contains { $0.ex == x } }.dropFirst(swaps))
    }

    private func row(_ k: Int) -> some View {
        let e = log.entries[k]
        return Button { editing = Correction(place: k, entry: e) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(P.name(e.ex)).font(.callout.weight(.semibold)).foregroundStyle(T.ink)
                    Text(detail(e)).font(.subheadline).foregroundStyle(T.sub)
                }
                Spacer(minLength: 0)
                if e.fast == true, e.mins == nil { Etiquette(L("Trop rapide"), encre: T.part, fond: T.partSoft) }
                RondEtat(etat: RondEtat.resultat(e.result))
            }
            .frame(minHeight: 46).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(e.result == "part" ? L("En partie") : e.result == "ok" ? L("Fait") : L("Non fait"))
        .accessibilityIdentifier("exercice-\(k)")
        .swipeActions { Button("Décocher", role: .destructive) { log.entries.remove(at: k) } }
    }

    /// « 20 kg · arrêté à 7 / 6 · Difficile »
    private func detail(_ e: Entry) -> String {
        var t: [String] = []
        if e.result == "skip" { t.append(L("Non fait")) }
        else if P.cardioEx.contains(e.ex) { t.append(ExerciseLine.cardioNote(e)) }
        else if e.kg > 0 { t.append(nf(e.kg) + " kg") }
        if e.result == "part", let l = e.last, !P.cardioEx.contains(e.ex) {
            t.append(e.fmt == "37" ? String(localized: "arrêté à \(l.map(String.init).joined(separator: " / "))") : String(localized: "Séries réussies : \(l.first ?? 0) sur \(series(e))"))
        }
        if let f = e.feel, T.feelLabels.indices.contains(f) { t.append(T.feelLabels[f]) }
        if e.extra == true { t.append(L("En plus · sans XP")) }
        return t.isEmpty ? L("Fait") : t.joined(separator: " · ")
    }

    /// Séries prévues de l'exercice (Force et classique)
    private func series(_ e: Entry) -> Int {
        guard let i = e.step, blocks.indices.contains(i) else { return 4 }
        return blocks[i].kind == .classic ? max(blocks[i].sets, 1) : 4
    }

    /// Un exercice en plus : d'abord son étape, puis la bibliothèque
    private var ajouter: some View {
        Menu {
            ForEach(Array(blocks.enumerated()), id: \.offset) { i, b in
                Button(P.stepTitle(b, index: i) + " · " + b.ex.map { P.name($0) }.joined(separator: ", ")) { addTo = i }
            }
        } label: { Text("Ajouter un exercice en plus") }
        .menuStyle(.button).buttonStyle(SecondaryButton())
        .accessibilityIdentifier("exercice-en-plus")
        .padding(.horizontal, 20).padding(.vertical, 12).background(T.bg)
    }

    private func correction(_ c: Correction) -> some View {
        EntryEditor(entry: c.entry, series: series(c.entry), minutes: Int(Series.planned(c.entry, in: log)), nouveau: c.place == nil) { e in
            if let k = c.place, log.entries.indices.contains(k) { log.entries[k] = e } else { log.entries.append(e) }
        } retirer: {
            if let k = c.place, log.entries.indices.contains(k) { log.entries.remove(at: k) }
        }
    }
}

extension View {
    /// Fenêtre à enregistrer : la fermer, en touchant ou en glissant vers la droite, demande d'abord s'il y a un changement à perdre
    func sansPerdre(_ modifie: Bool, demande: Binding<Bool>) -> some View { modifier(SansPerdre(modifie: modifie, demande: demande)) }
}

private struct SansPerdre: ViewModifier {
    let modifie: Bool
    @Binding var demande: Bool
    @Environment(\.dismiss) private var fermer

    func body(content: Content) -> some View {
        content
            .retourGlisse(!modifie)
            .interactiveDismissDisabled(modifie)
            .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { g in
                let t = g.translation
                if t.width > 1.3 * abs(t.height), Geste.ferme(t.width, vitesse: g.velocity.width) { demande = true }
            }, including: modifie ? .all : .subviews)
            .alert("Quitter sans enregistrer ?", isPresented: $demande) {
                Button("Quitter", role: .destructive) { fermer() }
                Button("Continuer", role: .cancel) {}
            } message: { Text("Tes changements seront perdus.") }
    }
}
