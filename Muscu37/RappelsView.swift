import SwiftUI
import UserNotifications

struct RappelsView: View {
    @Environment(Store.self) private var store
    @AppStorage("relOn") private var relOn = true
    @AppStorage("relTone") private var tone = "taquin"
    @AppStorage("relDays") private var days = 3
    @State private var editing: Rappel?
    @State private var authorized = true
    /// Notifications permises (remplacé dans les tests)
    var demander: @MainActor () async -> Bool = RappelsView.permission

    var body: some View {
        let rappels = RappelKind.allCases.flatMap { k in store.data.rappels.filter { $0.kind == k } }
        List {
            if !rappels.isEmpty {
                Section {
                    ForEach(rappels) { r in
                        Button { editing = r } label: { RappelRow(rappel: r) }
                            .buttonStyle(.plain)
                            .swipeActions {
                                Button("Supprimer", role: .destructive) { store.deleteRappel(r.id) }
                            }
                    }
                }
                .lignes()
            }
            Section {
                NavigationLink { MotivationView() } label: { LigneReglage(titre: L("Motivation et relances"), detail: relances, icone: "bell") }
                    .accessibilityIdentifier("reglages-motivation")
            }
            .lignes()
            if !authorized {
                Section {
                    CarteAction(titre: L("Tes rappels ne peuvent pas s'afficher"), texte: L("Les notifications sont coupées pour Muscu 3/7."),
                                bouton: L("Ouvrir les Réglages de l'iPhone"), couleur: T.ink, id: "rappels-reglages", action: ouvrirReglages)
                } header: { Text("Notifications coupées").sectionLabel() }
            }
        }
        .pageReglages("Rappels", ligne: 70)
        .boutonsDuBas {
            Button("Ajouter un rappel") { editing = Rappel.preset(.seance) }.buttonStyle(SecondaryButton()).accessibilityIdentifier("ajouter-rappel")
        }
        .sheet(item: $editing) { r in
            RappelEditor(rappel: r, nouveau: !store.data.rappels.contains { $0.id == r.id }).environment(store)
        }
        .task { authorized = await demander() }
    }

    private var relances: String {
        guard relOn, let t = Relances.tones.first(where: { $0.0 == tone }) else { return L("Coupées") }
        return String(localized: "\(t.1), après \(days) jours")
    }

    static func permission() async -> Bool {
        guard !Store.isUITest else { return true }
        let c = UNUserNotificationCenter.current()
        if await c.notificationSettings().authorizationStatus == .notDetermined { _ = try? await c.requestAuthorization(options: [.alert, .sound]) }
        return await c.notificationSettings().authorizationStatus != .denied
    }
}

struct RappelRow: View {
    @Environment(Store.self) private var store
    let rappel: Rappel

    var body: some View {
        let on = Binding<Bool>(
            get: { rappel.on },
            set: { v in var r = rappel; r.on = v; store.saveRappel(r) })
        HStack(spacing: 8) {
            LigneReglage(titre: rappel.kind.label, detail: RappelPlanner.summary(rappel), icone: rappel.kind.icon)
            Spacer(minLength: 0)
            Toggle("Actif", isOn: on).labelsHidden()
        }
        .contentShape(Rectangle())
    }
}

struct RappelEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var r: Rappel
    @State private var forever: Bool
    private let depart: Rappel
    let nouveau: Bool

    init(rappel: Rappel, nouveau: Bool) {
        _r = State(initialValue: rappel)
        _forever = State(initialValue: rappel.end == nil)
        depart = rappel
        self.nouveau = nouveau
    }

    private var time: Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: r.hour, minute: r.minute, second: 0, of: Date()) ?? Date() },
            set: { d in
                let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                r.hour = c.hour ?? 0
                r.minute = c.minute ?? 0
            })
    }

    private var endDate: Binding<Date> {
        Binding(get: { r.end ?? Calendar.current.date(byAdding: .month, value: 3, to: r.start) ?? r.start },
                set: { r.end = $0 })
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("Rappel actif", isOn: $r.on)
                    DatePicker("Heure", selection: time, displayedComponents: .hourAndMinute)
                    Picker("Type", selection: $r.kind) {
                        ForEach(RappelKind.allCases) { k in Text(k.label).tag(k) }
                    }
                    .tint(T.sub)
                    .onChange(of: r.kind, changerType)
                    .accessibilityIdentifier("rappel-type")
                }
                .lignes()
                Section { jours } header: { Text("Jours").sectionLabel() }
                    .listRowInsets(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
                Section { periode }.lignes()
                Section { prochains } header: { Text("Prochains rappels").sectionLabel() }
            }
            .pageReglages(r.kind == .seance ? "Rappel de séance" : "Rappel de pesée", ligne: 56)
            .boutonsDuBas {
                if !nouveau {
                    Button { store.deleteRappel(r.id); dismiss() } label: { Text("Supprimer").foregroundStyle(T.accent) }
                        .buttonStyle(SecondaryButton()).accessibilityIdentifier("supprimer-rappel")
                }
                Button("Enregistrer") { store.saveRappel(final); dismiss() }
                    .buttonStyle(PrimaryButton()).disabled(r.days.isEmpty).opacity(r.days.isEmpty ? 0.4 : 1)
                    .accessibilityIdentifier("enregistrer-rappel")
            }
            .formulaire(modifie: r != depart || forever != (depart.end == nil))
        }
    }

    /// Nouveau rappel pas encore réglé : les jours et l'heure habituels du type choisi
    private func changerType(_ avant: RappelKind, _ apres: RappelKind) {
        let a = Rappel.preset(avant), b = Rappel.preset(apres)
        guard nouveau, r.days == a.days, r.hour == a.hour, r.minute == a.minute else { return }
        r.days = b.days; r.hour = b.hour; r.minute = b.minute
    }

    private var jours: some View {
        HStack(spacing: 4) {
            ForEach(1...7, id: \.self) { d in
                let sel = r.days.contains(d)
                Button {
                    if sel { r.days.removeAll { $0 == d } } else { r.days.append(d) }
                } label: {
                    Text(RappelPlanner.dayLetters[d - 1])
                        .font(.callout.weight(.bold)).foregroundStyle(sel ? Color.white : T.ink)
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .background(Circle().fill(sel ? T.accent : Color(hex: 0xF1F1EE)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(RappelPlanner.dayNames[d - 1])
                .accessibilityAddTraits(sel ? .isSelected : [])
            }
        }
    }

    @ViewBuilder private var periode: some View {
        Picker("Répéter", selection: $r.everyWeeks) {
            Text("Chaque semaine").tag(1)
            Text("Toutes les 2 semaines").tag(2)
            Text("Toutes les 3 semaines").tag(3)
            Text("Toutes les 4 semaines").tag(4)
        }
        .tint(T.sub)
        DatePicker("Début", selection: $r.start, displayedComponents: .date)
        Picker("Fin", selection: $forever) {
            Text("Jamais").tag(true)
            Text("À une date").tag(false)
        }
        .tint(T.sub)
        if !forever { DatePicker("Dernier jour", selection: endDate, in: r.start..., displayedComponents: .date) }
    }

    @ViewBuilder private var prochains: some View {
        let next = RappelPlanner.occurrences(final, after: Date(), limit: 3)
        if !r.on { Text("Ce rappel est coupé.").foregroundStyle(T.sub) }
        else if next.isEmpty { Text("Aucun : choisis au moins un jour, ou vérifie les dates.").foregroundStyle(T.sub) }
        else {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(next, id: \.self) { d in
                    Text(d.formatted(.dateTime.weekday(.wide).day().month(.wide))).foregroundStyle(T.ink)
                }
            }
        }
    }

    private var final: Rappel {
        var x = r
        if forever { x.end = nil } else if x.end == nil { x.end = endDate.wrappedValue }
        return x.sanitized
    }
}
