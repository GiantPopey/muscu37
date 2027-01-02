import SwiftUI

/// Modifier le programme : ordre des étapes, exercices, type d'étape. Rien n'est changé avant « Enregistrer ».
struct ProgramEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let initialDay: String
    @State private var days: [Day] = []
    /// Programme à l'ouverture : différent, on demande avant de fermer
    @State private var depart: [Day] = []
    @State private var dayId = "lun"
    @State private var adding: AddTarget?
    @State private var confirmReset = false
    /// « Revenir au programme d'usine » : appliqué seulement par « Enregistrer »
    @State private var usine = false
    /// Nouvelle étape choisie : pour cette séance seulement, ou dans le programme ?
    @State private var newStep: String?
    /// Exercice retiré (« − ») ou ajouté à une étape : même question
    @State private var change: Change?
    /// Étape glissée vers la gauche, et celle que la roue a ouverte
    @State private var glissee: String?
    @State private var reglee: String?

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
            questions(ScrollViewReader { proxy in
                liste.onChange(of: reglee) { _, r in
                    guard r != nil else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { withAnimation(.snappy) { proxy.scrollTo("semaines", anchor: .bottom) } }
                }
            })
            .navigationTitle("Mes séances")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Button("Enregistrer") {
                    store.enregistrerProgramme(days, usine: usine)
                    dismiss()
                }
                .buttonStyle(PrimaryButton()).accessibilityIdentifier("enregistrer-programme")
                .padding(.horizontal, 20).padding(.vertical, 12).background(T.bg)
            }
            .formulaire(modifie: days != depart, annuler: true)
            .onAppear {
                if days.isEmpty {
                    // Les étapes ajoutées pour une séance passée ne servent plus
                    days = store.program.map { d in var d = d; d.plan = Edition.nettoyer(d.plan, avant: store.draftDate(d.id, store.week)); return d }
                    depart = days
                    dayId = initialDay
                }
            }
        }
    }

    private var liste: some View {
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
                etapes(i)
                if let b = days[i].plan.first(where: { $0.id == reglee }) { reglages(i, b) }
                Section {
                    Button("Ajouter une étape") { adding = AddTarget(blockId: nil) }
                        .buttonStyle(SecondaryButton()).accessibilityIdentifier("ajouter-etape")
                    Button("Revenir au programme d'usine") { confirmReset = true }
                        .buttonStyle(.borderless).font(.callout.weight(.semibold)).foregroundStyle(T.sub).frame(maxWidth: .infinity, minHeight: 44)
                        .accessibilityIdentifier("programme-usine")
                }
                .listRowBackground(Color.clear).listRowSeparator(.hidden).listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 8, trailing: 0))
            }
        }
        .listStyle(.insetGrouped).listSectionSpacing(14).scrollContentBackground(.hidden).background(T.bg)
        .contentMargins(.top, 8, for: .scrollContent)
        .environment(\.editMode, .constant(.active))
        .onChange(of: dayId) { glissee = nil; reglee = nil }
    }

    private func etapes(_ i: Int) -> some View {
        Section {
            ForEach(Array(visibles(i).map { days[i].plan[$0] }.enumerated()), id: \.element.id) { n, b in
                Glissable(ouvert: Binding(get: { glissee == b.id }, set: { glissee = $0 ? b.id : nil }), tempo: nil, nom: L("Supprimer"), retirer: { supprimer(b, i) }) {
                    LigneEtape(number: n + 1, block: b, fmt: P.fmt(b, upper: days[i].upper, week: b.week ?? store.week),
                               retires: Edition.retires(b, days[i].plan), ouverte: reglee == b.id) { withAnimation(.snappy) { reglee = reglee == b.id ? nil : b.id } }
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 6))
            }
            .onMove { deplacer(i, $0, $1) }
        } header: {
            Text("Glisse les traits pour changer l'ordre").font(.subheadline).textCase(nil).foregroundStyle(T.sub)
        } footer: {
            Text("Glisse une étape vers la gauche pour la supprimer.")
        }
    }

    /// Ce que la roue ouvre, sous la liste : exercices, type et semaines de l'étape
    @ViewBuilder private func reglages(_ i: Int, _ b: Block) -> some View {
        let lie = Binding(get: { days[i].plan.first { $0.id == b.id } ?? b },
                          set: { v in if let j = days[i].plan.firstIndex(where: { $0.id == b.id }) { days[i].plan[j] = v } })
        Section {
            ReglageEtape(block: lie, retires: Edition.retires(b, days[i].plan), onAdd: { adding = AddTarget(blockId: b.id) },
                         onMinus: { minus($0, b) }, onRemettre: { remettre($0, b) })
                .listRowInsets(EdgeInsets(top: 5, leading: 18, bottom: 5, trailing: 16))
        } header: {
            Text("Étape \((visibles(i).firstIndex { days[i].plan[$0].id == b.id } ?? 0) + 1)").sectionLabel()
        }
        Section {
            Picker("Semaines", selection: lie.week) {
                Text("Chaque semaine").tag(String?.none)
                Text("Semaine A").tag(String?("A"))
                Text("Semaine B").tag(String?("B"))
            }
            .pickerStyle(.segmented).listRowBackground(Color.clear).listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
            Text(b.week == nil ? "Elle revient à chaque séance." : "Elle revient une semaine sur deux.").font(.subheadline).foregroundStyle(T.sub)
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 0)).id("semaines")
        } header: { Text("Semaines").sectionLabel() }
    }

    private func supprimer(_ b: Block, _ i: Int) {
        withAnimation(.snappy) {
            glissee = nil
            if reglee == b.id { reglee = nil }
            let ids = [b.id] + [b.base].compactMap { $0 }
            days[i].plan.removeAll { ids.contains($0.id) || ids.contains($0.base ?? "") }
        }
    }

    private func questions(_ page: some View) -> some View {
        page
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
            Button("Revenir au programme d'usine", role: .destructive) { days = P.defaultDays; usine = true; reglee = nil }
        } message: {
            Text("Celui livré avec l'appli, sans tes changements. Il ne s'applique qu'avec « Enregistrer ». Tes séances enregistrées sont gardées.")
        }
    }
}

extension Store {
    /// « Enregistrer » de l'éditeur : programme d'usine resté tel quel = plus de programme modifié
    @MainActor func enregistrerProgramme(_ days: [Day], usine: Bool) {
        // Coach réduit sur une séance dont les étapes changent : il se ferme, les séries faites sont gardées, « Reprendre » le rouvre à la bonne étape
        let coach = CoachEngine.shared
        if coach.active, !coach.free {
            let avant = program.first { $0.id == coach.dayId }?.plan, apres = (usine && days == P.defaultDays ? P.defaultDays : days).first { $0.id == coach.dayId }?.plan
            if avant != apres { coach.quit() }
        }
        suivreSeancesEnCours {
            if usine && days == P.defaultDays { resetProgram(); return }
            setProgram(days.map { d in var d = d; d.plan = Edition.nettoyer(d.plan, avant: draftDate(d.id, week)); return d })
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
           Set(v.ex) == Set(o.ex) { Edition.remettre(b.id, &days[i].plan); reglee = o.id }
    }

    private func appliquer(_ d: String?) {
        guard let c = change, let i = di else { return }
        if c.ajout { Edition.ajouter(c.x, a: c.block, &days[i].plan, jour: d) }
        else { Edition.retirer(c.x, de: c.block, &days[i].plan, jour: d) }
        // Changée pour aujourd'hui : l'étape a laissé la place à sa version du jour, la roue la suit
        if reglee == c.block, let v = days[i].plan.first(where: { $0.base == c.block && $0.only == d && d != nil }) { reglee = v.id }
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
