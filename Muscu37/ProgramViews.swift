import SwiftUI

/// Modifier le programme : ordre des étapes, exercices, type d'étape. Rien n'est changé avant « Enregistrer ».
struct ProgramEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let initialDay: String
    @State private var days: [Day] = []
    @State private var dayId = "lun"
    @State private var adding: AddTarget?
    @State private var confirmReset = false
    /// Nouvelle étape choisie : pour cette séance seulement, ou dans le programme ?
    @State private var newStep: String?

    struct AddTarget: Identifiable {
        var id: String { blockId ?? "new" }
        var blockId: String?
    }

    private var di: Int? { days.firstIndex { $0.id == dayId } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Jour", selection: $dayId) {
                        ForEach(days) { d in Text(d.titleL).tag(d.id) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                if let i = di {
                    Section {
                        ForEach(Array(days[i].plan.enumerated()), id: \.element.id) { n, b in
                            BlockEditorRow(number: n + 1, block: Binding(get: { days[i].plan[safe: n] ?? b },
                                                                        set: { if n < days[i].plan.count { days[i].plan[n] = $0 } }),
                                           onAdd: { adding = AddTarget(blockId: b.id) })
                        }
                        .onMove { days[i].plan.move(fromOffsets: $0, toOffset: $1) }
                        .onDelete { days[i].plan.remove(atOffsets: $0) }
                    } header: {
                        Text("\(days[i].titleL) · glisse ≡ pour changer l'ordre")
                    } footer: {
                        Text("Balaie une étape vers la gauche pour la supprimer. Les étapes « Sem. A » ou « Sem. B » n'apparaissent qu'une semaine sur deux.")
                    }
                    Section {
                        Button { adding = AddTarget(blockId: nil) } label: {
                            Label("Ajouter une étape", systemImage: "plus.circle.fill").font(.headline)
                        }
                        .accessibilityIdentifier("ajouter-etape")
                    }
                    Section {
                        Button("Rétablir le programme d'origine", role: .destructive) { confirmReset = true }
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Modifier le programme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        store.setProgram(days.map { d in var d = d; d.plan.removeAll { $0.ex.isEmpty }; return d })
                        dismiss()
                    }
                    .bold()
                }
            }
            .sheet(item: $adding) { t in
                ExerciseLibrary(title: t.blockId == nil ? L("Nouvelle étape") : L("Ajouter au superset"), bikeTypes: t.blockId == nil) { x in
                    guard let i = di else { return }
                    if let id = t.blockId, let n = days[i].plan.firstIndex(where: { $0.id == id }) {
                        if days[i].plan[n].ex.count < 2 && !days[i].plan[n].ex.contains(x) { days[i].plan[n].ex.append(x) }
                    } else {
                        newStep = x
                    }
                }
                .environment(store)
            }
            .confirmationDialog("Ajouter « \(newStep.map { P.name($0, fmt: "cardio") } ?? "") »", isPresented: Binding(get: { newStep != nil }, set: { if !$0 { newStep = nil } }),
                                titleVisibility: .visible) {
                Button("Pour la séance d'aujourd'hui seulement") { addStep(only: store.draftDate(dayId, store.week)) }
                Button("Dans le programme") { addStep(only: nil) }
                Button("Annuler", role: .cancel) { newStep = nil }
            } message: {
                Text("Au plus 8 étapes rapportent de l'XP dans une séance.")
            }
            .confirmationDialog("Revenir au programme d'origine ? Tes séances enregistrées sont gardées.", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Rétablir", role: .destructive) {
                    store.resetProgram()
                    days = store.program
                }
            }
            .onAppear {
                if days.isEmpty {
                    // Les étapes ajoutées pour une séance passée ne servent plus
                    days = store.program.map { d in var d = d; d.plan.removeAll { b in b.only.map { $0 < store.draftDate(d.id, store.week) } ?? false }; return d }
                    dayId = initialDay
                }
            }
        }
    }
}

extension ProgramEditor {
    private func addStep(only: String?) {
        guard let x = newStep, let i = di else { return }
        days[i].plan.append(P.newStep(x, only: only))
        newStep = nil
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

struct BlockEditorRow: View {
    let number: Int
    @Binding var block: Block
    let onAdd: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Étape \(number)").font(.caption.weight(.heavy)).textCase(.uppercase).foregroundStyle(T.sub)
                if block.only != nil {
                    Text("Aujourd'hui seulement").font(.caption2.bold()).foregroundStyle(T.accent)
                        .padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(T.accentSoft))
                }
                if let w = block.week {
                    Text("Sem. \(w)").font(.caption2.bold()).padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Capsule().fill(T.line))
                }
                Spacer()
                Menu {
                    // Le cardio garde son type (minuteur, sans charge) ; on ne transforme pas une étape de musculation en cardio
                    if block.kind != .cardio {
                        Picker("Type", selection: $block.kind) {
                            ForEach(Kind.allCases.filter { $0 != .cardio }) { k in Text(k.label).tag(k) }
                        }
                    } else if block.fractionne {
                        Picker("Répétitions", selection: Binding(get: { block.intervals }, set: { block.sets = $0 })) {
                            ForEach([6, 8, 10], id: \.self) { n in Text("\(n) × (1 min fort, 1 min facile) · \(8 + 2 * n) min").tag(n) }
                        }
                    } else {
                        Picker("Durée", selection: $block.reps) {
                            ForEach(["20", "40", "60"], id: \.self) { m in Text("\(m) min").tag(m) }
                        }
                    }
                    Picker("Semaines", selection: $block.week) {
                        Text("Toutes les semaines").tag(String?.none)
                        Text("Semaine A seulement").tag(String?("A"))
                        Text("Semaine B seulement").tag(String?("B"))
                    }
                } label: {
                    Text(block.kind.label).font(.caption.bold())
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Capsule().strokeBorder(Color(hex: 0xD6D6D1)))
                }
                .buttonStyle(.borderless)
            }
            ForEach(block.ex, id: \.self) { x in
                HStack(spacing: 10) {
                    Button {
                        block.ex.removeAll { $0 == x }
                    } label: {
                        Image(systemName: "minus.circle.fill").foregroundStyle(.red).font(.title3)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Retirer \(P.name(x))")
                    Image(systemName: P.icon(x)).foregroundStyle(T.accent).frame(width: 26)
                    if block.kind == .cardio {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(P.name(x, fmt: block.fractionne ? "cardioF" : "cardio")).font(.subheadline.bold())
                            Text(P.subtitle(block, fmt: "")).font(.caption).foregroundStyle(T.sub).fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        Text(P.name(x)).font(.subheadline.bold())
                    }
                }
            }
            // Pas de superset avec le vélo
            if block.ex.count < 2 && block.kind != .cardio {
                Button(action: onAdd) {
                    Label(block.ex.isEmpty ? L("Choisir un exercice") : L("Ajouter un 2e exercice (superset)"), systemImage: "plus")
                        .font(.subheadline)
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(.vertical, 4)
    }
}

/// Bibliothèque d'exercices avec icônes, recherche, filtres et création d'un exercice.
struct ExerciseLibrary: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let title: String
    /// Nouvelle étape : le vélo se propose en « tranquille » et « fractionné »
    var bikeTypes = false
    let onPick: (String) -> Void
    @State private var query = ""
    @State private var group = L("Tous")
    @State private var creating = false
    @State private var newName = ""

    private var all: [String] {
        var ids: [String] = []
        for g in P.groups where group == L("Tous") || g.name == group { ids += g.ex }
        if group == L("Tous") || group == L("Mes exercices") { ids += store.data.customEx.keys.sorted() }
        if bikeTypes, let i = ids.firstIndex(of: "velo") { ids.insert(P.veloF, at: i + 1) }
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return q.isEmpty ? ids : ids.filter { label($0).lowercased().contains(q) }
    }

    private func label(_ x: String) -> String { bikeTypes ? P.name(x, fmt: "cardio") : P.name(x)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach([L("Tous")] + P.groups.map { $0.name } + (store.data.customEx.isEmpty ? [] : [L("Mes exercices")]), id: \.self) { g in
                                Button { group = g } label: {
                                    Text(g).font(.subheadline.bold())
                                        .padding(.horizontal, 14).padding(.vertical, 8)
                                        .background(Capsule().fill(group == g ? T.accent : T.card))
                                        .foregroundStyle(group == g ? .white : T.ink)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                        ForEach(all, id: \.self) { x in
                            Button {
                                onPick(x)
                                dismiss()
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    Image(systemName: P.icon(x)).font(.system(size: 28)).foregroundStyle(T.accent)
                                    Text(label(x)).font(.footnote.bold()).foregroundStyle(T.ink)
                                        .multilineTextAlignment(.leading).lineLimit(3)
                                    Spacer(minLength: 0)
                                }
                                .padding(10)
                                .frame(maxWidth: .infinity, minHeight: 108, alignment: .topLeading)
                                .card()
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Button { creating = true } label: {
                        Label("Créer mon exercice", systemImage: "plus.circle").font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                    }
                    .buttonStyle(SecondaryButton())
                }
                .padding(16)
            }
            .background(T.bg)
            .searchable(text: $query, prompt: L("Rechercher un exercice"))
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } } }
            .alert("Nouvel exercice", isPresented: $creating) {
                TextField("Nom de l'exercice", text: $newName)
                Button("Créer") {
                    if let id = store.addCustom(newName) {
                        onPick(id)
                        dismiss()
                    }
                    newName = ""
                }
                Button("Annuler", role: .cancel) { newName = "" }
            } message: {
                Text("Il rejoindra ta bibliothèque, avec une icône d'haltère.")
            }
        }
    }
}
