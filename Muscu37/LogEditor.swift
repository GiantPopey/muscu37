import SwiftUI

/// Modifier une séance déjà enregistrée (aujourd'hui ou passée).
/// Les étapes du programme restent les mêmes ; on peut changer un résultat, une charge, un ressenti,
/// décocher un exercice, cocher un exercice oublié ou en ajouter un en plus (sans XP).
struct LogEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var log: LogItem
    @State private var editing: EntryRef?
    @State private var addTo: Int?
    @State private var confirmDelete = false

    struct EntryRef: Identifiable { let i: Int; var id: Int { i } }

    private var day: Day { P.day(log.day) }
    private var blocks: [Block] { day.blocks(log.week, on: log.date) }

    var body: some View {
        NavigationStack {
            List {
                if let w = log.warm { Label("Échauffement · \(w / 60) min", systemImage: "figure.walk") }
                ForEach(Array(blocks.enumerated()), id: \.offset) { i, b in
                    let f = P.fmt(b, upper: day.upper, week: log.week)
                    Section(P.stepTitle(b, index: i)) {
                        // Exercices notés (y compris un remplaçant), puis ceux ajoutés en plus
                        ForEach(log.entries.indices.filter { log.entries[$0].step == i }, id: \.self) { k in row(k) }
                        // Exercices prévus mais pas notés : on peut les cocher
                        ForEach(missing(b, step: i, fmt: f), id: \.self) { x in
                            Button {
                                log.entries.append(Entry(ex: x, fmt: f, kg: store.startKg(x, f) ?? 0, ok: true, step: i, res: "ok"))
                                editing = EntryRef(i: log.entries.count - 1)
                            } label: {
                                HStack(spacing: 12) {
                                    ResultDot(state: nil)
                                    Text(P.name(x)).foregroundStyle(T.sub)
                                    Spacer()
                                    Text("Cocher").font(.caption.weight(.heavy)).foregroundStyle(T.accent)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        Button { addTo = i } label: { Label("Ajouter un exercice en plus", systemImage: "plus") }
                            .font(.subheadline)
                    }
                }
                // Étapes qui ne sont plus au programme (ajoutées pour cette séance seulement, ou supprimées depuis)
                let orphans = log.entries.indices.filter { ($0 < log.entries.count) && (log.entries[$0].step ?? 999) >= blocks.count }
                if !orphans.isEmpty {
                    Section("Autres étapes") { ForEach(orphans, id: \.self) { k in row(k) } }
                }
                Section {
                    Button("Supprimer la séance", role: .destructive) { confirmDelete = true }
                } footer: {
                    Text("Une séance enregistrée garde au plus l'XP qu'elle avait : décocher en retire, cocher ou corriger n'en ajoute pas. (Avant l'enregistrement, le rattrapage proposé au retour en rapporte encore.) Un exercice ajouté en plus compte dans l'historique et les charges, sans XP.")
                }
            }
            .navigationTitle(day.titleL)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // Sur deux lignes : la date tient entre les deux boutons
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text(day.titleL).font(.headline)
                        Text(D.label(log.date)).font(.caption).foregroundStyle(T.sub)
                    }
                }
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        if log.entries.isEmpty { confirmDelete = true } else { store.updateLog(log); Haptics.success(); dismiss() }
                    }
                    .accessibilityIdentifier("enregistrer-seance")
                }
            }
            .sheet(item: $editing) { r in
                if r.i < log.entries.count {
                    EntryEditor(entry: $log.entries[r.i]) {
                        // On retire l'exercice une fois la feuille fermée (sa liaison n'est plus lue)
                        editing = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            if r.i < log.entries.count { log.entries.remove(at: r.i) }
                        }
                    }
                        .presentationDetents([.medium, .large])
                }
            }
            .sheet(isPresented: Binding(get: { addTo != nil }, set: { if !$0 { addTo = nil } })) {
                ExerciseLibrary(title: L("Ajouter à cette étape")) { x in
                    guard let i = addTo, i < blocks.count else { return }
                    let f = P.fmt(blocks[i], upper: day.upper, week: log.week)
                    var e = Entry(ex: x, fmt: f, kg: store.startKg(x, f) ?? 0, ok: true, step: i, res: "ok")
                    e.extra = true
                    log.entries.append(e)
                    addTo = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { editing = EntryRef(i: log.entries.count - 1) }
                }
                .environment(store)
            }
            .alert("Supprimer cette séance ?", isPresented: $confirmDelete) {
                Button("Supprimer", role: .destructive) { store.deleteLog(log.id); Haptics.success(); dismiss() }
                Button("Annuler", role: .cancel) {}
            } message: {
                Text("L'XP gagnée avec cette séance sera retirée.")
            }
        }
    }

    /// Exercices prévus de l'étape sans résultat noté (un remplaçant compte pour un exercice prévu)
    private func missing(_ b: Block, step i: Int, fmt f: String) -> [String] {
        let noted = log.entries.filter { $0.step == i && $0.extra != true }
        let swaps = noted.filter { !b.ex.contains($0.ex) }.count
        return Array(b.ex.filter { x in !noted.contains { $0.ex == x } }.dropFirst(swaps))
    }

    private func row(_ k: Int) -> some View {
        let e = log.entries[k]
        return Button { editing = EntryRef(i: k) } label: {
            HStack(spacing: 12) {
                ResultDot(state: e.result)
                VStack(alignment: .leading, spacing: 1) {
                    Text(P.name(e.ex)).font(.subheadline.weight(.bold)).foregroundStyle(e.result == "skip" ? T.sub : T.ink)
                    if e.extra == true { Text("En plus · sans XP").font(.caption).foregroundStyle(T.sub) }
                }
                Spacer()
                if e.fmt.hasPrefix("cardio") { Text(ExerciseLine.cardioNote(e)).font(.caption).foregroundStyle(T.sub) }
                else if e.kg > 0 { Text("\(nf(e.kg)) kg").monospacedDigit().foregroundStyle(T.sub) }
            }
        }
        .buttonStyle(.plain)
        .swipeActions { Button("Décocher", role: .destructive) { log.entries.remove(at: k) } }
    }
}

/// Résultat, charge et ressenti d'un exercice d'une séance enregistrée
struct EntryEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var entry: Entry
    let onRemove: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Picker("Résultat", selection: Binding(get: { entry.result }, set: { s in
                    entry.res = s
                    entry.ok = s == "ok"
                    entry.last = s == "part" ? (entry.last ?? [7, 6]) : nil
                    if s == "skip" { entry.feel = nil }
                })) {
                    Text("Fait").tag("ok")
                    Text("En partie").tag("part")
                    Text("Non fait").tag("skip")
                }
                .pickerStyle(.segmented)
                if entry.result != "skip", entry.fmt.hasPrefix("cardio") {
                    // Vélo : durée, calories, résistance, distance (pas de charge)
                    Section { CardioFields(data: $entry, fractionne: entry.fmt == "cardioF", last: nil) }
                        .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                    Section("Comment c'était ?") { FeelChooser(feel: $entry.feel, hints: T.cardioHints) }
                } else if entry.result != "skip" {
                    HStack {
                        Text("Charge")
                        Spacer()
                        TextField("kg", value: Binding(get: { entry.kg }, set: { entry.kg = Store.clampKg($0) ?? entry.kg }),
                                  format: .number.precision(.fractionLength(0...1)))
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80)
                        Text("kg").foregroundStyle(T.sub)
                    }
                    Section("Comment c'était ?") { FeelChooser(feel: $entry.feel) }
                }
                Section {
                    Button("Décocher cet exercice", role: .destructive) { onRemove() }
                }
            }
            .navigationTitle(P.name(entry.ex)).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }
    }
}
