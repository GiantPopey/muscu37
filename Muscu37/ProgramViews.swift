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
    /// « Revenir au programme d'usine » : appliqué seulement par « Enregistrer »
    @State private var usine = false
    /// Nouvelle étape choisie : pour cette séance seulement, ou dans le programme ?
    @State private var newStep: String?
    /// Exercice retiré (« − ») ou ajouté à une étape : même question
    @State private var change: Change?

    struct Change { var x: String; var block: String; var ajout: Bool }

    struct AddTarget: Identifiable {
        var id: String { blockId ?? "new" }
        var blockId: String?
    }

    private var di: Int? { days.firstIndex { $0.id == dayId } }
    /// Date de la séance du jour choisi (les changements « aujourd'hui seulement » portent cette date)
    private var jour: String { store.draftDate(dayId, store.week) }
    /// Étapes affichées : l'étape du programme masquée aujourd'hui cède la place à sa version du jour
    private func visibles(_ i: Int) -> [Int] { days[i].plan.indices.filter { days[i].plan[$0].sauf != jour } }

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
                        let vis = visibles(i)
                        ForEach(Array(vis.enumerated()), id: \.element) { n, k in
                            let b = days[i].plan[k]
                            BlockEditorRow(number: n + 1, block: Binding(get: { days[i].plan.first { $0.id == b.id } ?? b },
                                                                        set: { v in if let j = days[i].plan.firstIndex(where: { $0.id == b.id }) { days[i].plan[j] = v } }),
                                           retires: Edition.retires(b, days[i].plan),
                                           onAdd: { adding = AddTarget(blockId: b.id) },
                                           onMinus: { x in minus(x, b) },
                                           onRemettre: { x in remettre(x, b) })
                        }
                        .onMove { deplacer(i, $0, $1) }
                        .onDelete { off in
                            let ids = off.map { days[i].plan[vis[$0]] }.flatMap { [$0.id] + [$0.base].compactMap { $0 } }
                            days[i].plan.removeAll { ids.contains($0.id) || ids.contains($0.base ?? "") }
                        }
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
                        Button("Revenir au programme d'usine", role: .destructive) { confirmReset = true }
                            .accessibilityIdentifier("programme-usine")
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Programme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        if usine && days == P.defaultDays { store.resetProgram(); dismiss(); return }
                        store.setProgram(days.map { d in var d = d; d.plan = Edition.nettoyer(d.plan, avant: store.draftDate(d.id, store.week)); return d })
                        dismiss()
                    }
                    .bold()
                }
            }
            .sheet(item: $adding) { t in
                ExerciseLibrary(title: t.blockId == nil ? L("Nouvelle étape") : L("Ajouter au superset"), bikeTypes: t.blockId == nil) { x in
                    guard let i = di else { return }
                    if let id = t.blockId, let n = days[i].plan.firstIndex(where: { $0.id == id }) {
                        let b = days[i].plan[n]
                        // Étape vide, ou ajoutée pour aujourd'hui seulement : pas de question
                        if b.ex.isEmpty || (b.only != nil && b.base == nil) { Edition.ajouter(x, a: id, &days[i].plan, jour: nil) }
                        else if b.ex.count < Edition.maxEx && !b.ex.contains(x) { change = Change(x: x, block: id, ajout: true) }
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
            .confirmationDialog(changeTitle, isPresented: Binding(get: { change != nil }, set: { if !$0 { change = nil } }), titleVisibility: .visible) {
                Button("Pour la séance d'aujourd'hui seulement") { appliquer(jour) }
                if !retraitDuJour {
                    Button(change?.ajout == false ? L("Retirer du programme") : L("Dans le programme"), role: change?.ajout == false ? .destructive : nil) { appliquer(nil) }
                }
                Button("Annuler", role: .cancel) { change = nil }
            } message: {
                Text(changeMessage)
            }
            .confirmationDialog("Revenir au programme d'usine ?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Revenir au programme d'usine", role: .destructive) { days = P.defaultDays; usine = true }
            } message: {
                Text("Celui livré avec l'appli, sans tes changements. Il ne s'applique qu'avec « Enregistrer ». Tes séances enregistrées sont gardées.")
            }
            .onAppear {
                if days.isEmpty {
                    // Les étapes ajoutées pour une séance passée ne servent plus
                    days = store.program.map { d in var d = d; d.plan = Edition.nettoyer(d.plan, avant: store.draftDate(d.id, store.week)); return d }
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

    private func minus(_ x: String, _ b: Block) {
        guard let i = di else { return }
        // Étape ajoutée pour aujourd'hui seulement : on retire sans question
        if b.only != nil && b.base == nil { Edition.retirer(x, de: b.id, &days[i].plan, jour: nil) }
        else { change = Change(x: x, block: b.id, ajout: false) }
    }

    /// ↺ : l'exercice retiré aujourd'hui revient ; si l'étape redevient celle du programme, la version du jour disparaît
    private func remettre(_ x: String, _ b: Block) {
        guard let i = di else { return }
        Edition.ajouter(x, a: b.id, &days[i].plan, jour: nil)
        if let v = days[i].plan.first(where: { $0.id == b.id }), let o = days[i].plan.first(where: { $0.id == b.base }),
           Set(v.ex) == Set(o.ex) { Edition.remettre(b.id, &days[i].plan) }
    }

    private func appliquer(_ d: String?) {
        guard let c = change, let i = di else { return }
        if c.ajout { Edition.ajouter(c.x, a: c.block, &days[i].plan, jour: d) }
        else { Edition.retirer(c.x, de: c.block, &days[i].plan, jour: d) }
        change = nil
    }

    /// Retrait d'un exercice ajouté pour aujourd'hui seulement : une seule proposition
    private var retraitDuJour: Bool {
        guard let c = change, !c.ajout, let i = di, let b = days[i].plan.first(where: { $0.id == c.block }) else { return false }
        return Edition.duJourSeulement(c.x, b, days[i].plan)
    }

    private var numero: Int {
        guard let c = change, let i = di else { return 0 }
        return (visibles(i).firstIndex { days[i].plan[$0].id == c.block } ?? 0) + 1
    }

    private var changeTitle: String {
        guard let c = change else { return "" }
        return c.ajout ? String(localized: "Ajouter « \(P.name(c.x)) » à l'étape \(numero)") : String(localized: "Retirer « \(P.name(c.x)) »")
    }

    private var changeMessage: String {
        guard let c = change, let i = di, let b = days[i].plan.first(where: { $0.id == c.block }) else { return "" }
        let autre = b.ex.first { $0 != c.x }.map { P.name($0) }
        if c.ajout { return autre.map { String(localized: "L'étape \(numero) devient un superset avec \($0).") } ?? "" }
        return autre.map { String(localized: "L'étape \(numero) garde \($0) seul.") } ?? String(localized: "L'étape \(numero) disparaît.")
    }

    /// Glisser ≡ : une étape modifiée aujourd'hui garde son étape du programme juste avant elle
    private func deplacer(_ i: Int, _ from: IndexSet, _ to: Int) {
        var groupes = visibles(i).map { k -> [Block] in
            let b = days[i].plan[k]
            return (days[i].plan.first { $0.id == b.base && $0.sauf == jour }.map { [$0] } ?? []) + [b]
        }
        groupes.move(fromOffsets: from, toOffset: to)
        days[i].plan = groupes.flatMap { $0 }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

struct BlockEditorRow: View {
    let number: Int
    @Binding var block: Block
    /// Exercices retirés pour aujourd'hui seulement (barrés, ↺ pour les remettre)
    var retires: [String] = []
    let onAdd: () -> Void
    var onMinus: (String) -> Void = { _ in }
    var onRemettre: (String) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Étape \(number)").font(.caption.weight(.heavy)).textCase(.uppercase).foregroundStyle(T.sub)
                if block.base != nil {
                    Text("Modifiée aujourd'hui").font(.caption2.bold()).foregroundStyle(T.accent)
                        .padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(T.accentSoft))
                } else if block.only != nil {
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
                        onMinus(x)
                    } label: {
                        Image(systemName: "minus.circle.fill").foregroundStyle(.red).font(.title3)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Retirer \(P.name(x))")
                    .accessibilityIdentifier("retirer-\(x)")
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
            ForEach(retires, id: \.self) { x in
                HStack(spacing: 10) {
                    Button { onRemettre(x) } label: {
                        Image(systemName: "arrow.counterclockwise").foregroundStyle(T.sub).font(.title3.weight(.semibold))
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Remettre \(P.name(x))")
                    .accessibilityIdentifier("remettre-\(x)")
                    Image(systemName: P.icon(x)).foregroundStyle(T.accent.opacity(0.4)).frame(width: 26)
                    Text(P.name(x)).font(.subheadline.bold()).strikethrough().foregroundStyle(T.sub)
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
    @State private var cree: String?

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
            // Choisi une fois la fiche refermée : une question posée pendant la fermeture ne s'afficherait pas
            .sheet(isPresented: $creating, onDismiss: { if let id = cree { onPick(id); dismiss() } }) {
                NouvelExercice { cree = $0 }.environment(store).presentationDetents([.medium])
            }
        }
    }
}

/// Créer un exercice : son nom, et s'il se fait un côté à la fois
struct NouvelExercice: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let onCree: (String) -> Void
    @State private var nom = ""
    @State private var unCote = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nom de l'exercice", text: $nom).accessibilityIdentifier("nouvel-exercice-nom")
                    Toggle("Un côté à la fois", isOn: $unCote).tint(T.accent).accessibilityIdentifier("nouvel-exercice-cote")
                } footer: {
                    Text("Il rejoindra ta bibliothèque, avec une icône d'haltère. Un côté à la fois : le coach fait la gauche, puis la droite, à chaque série.")
                }
            }
            .navigationTitle("Nouvel exercice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Créer") {
                        guard let id = store.addCustom(nom, unCote: unCote) else { return }
                        onCree(id)
                        dismiss()
                    }
                    .disabled(nom.trimmingCharacters(in: .whitespaces).isEmpty)
                    .accessibilityIdentifier("nouvel-exercice-creer")
                }
            }
        }
    }
}
