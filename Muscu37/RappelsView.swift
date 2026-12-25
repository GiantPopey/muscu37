import SwiftUI
import UserNotifications
import UIKit

struct RappelsView: View {
    @Environment(Store.self) private var store
    @State private var editing: Rappel?
    @State private var authorized = true

    var body: some View {
        List {
            if !authorized {
                Section {
                    Text("Les notifications sont désactivées pour Muscu 3/7 : les rappels ne pourront pas s'afficher.")
                    Button("Ouvrir les Réglages de l'iPhone") {
                        if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
                    }
                }
            }
            ForEach(RappelKind.allCases) { kind in
                Section {
                    ForEach(store.data.rappels.filter { $0.kind == kind }) { r in
                        Button { editing = r } label: { RappelRow(rappel: r) }
                            .buttonStyle(.plain)
                            .swipeActions {
                                Button("Supprimer", role: .destructive) { store.deleteRappel(r.id) }
                            }
                    }
                    Button {
                        editing = Rappel.preset(kind)
                    } label: {
                        Label("Ajouter un rappel de \(kind.label.lowercased())", systemImage: "plus")
                    }
                } header: {
                    Text(kind == .seance ? L("Séances") : L("Pesées"))
                }
            }
            Section {
                NavigationLink("Motivation et relances") { MotivationView() }.accessibilityIdentifier("reglages-motivation")
            }
            Section {
                EmptyView()
            } footer: {
                Text("Les rappels arrivent comme des notifications de l'app, même app fermée. Glisse un rappel vers la gauche pour le supprimer.")
            }
        }
        .navigationTitle("Rappels")
        .sheet(item: $editing) { r in
            RappelEditor(rappel: r) { saved in store.saveRappel(saved) }
        }
        .task {
            guard !Store.isUITest else { return }
            let s = await UNUserNotificationCenter.current().notificationSettings()
            if s.authorizationStatus == .notDetermined {
                _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            }
            let s2 = await UNUserNotificationCenter.current().notificationSettings()
            authorized = s2.authorizationStatus != .denied
        }
    }
}

struct RappelRow: View {
    @Environment(Store.self) private var store
    let rappel: Rappel

    var body: some View {
        let on = Binding<Bool>(
            get: { rappel.on },
            set: { v in var r = rappel; r.on = v; store.saveRappel(r) })
        HStack(spacing: 12) {
            Image(systemName: rappel.kind.icon)
                .foregroundColor(rappel.on ? Color.accentColor : Color.secondary)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(String(rappel.hour) + ":" + (rappel.minute < 10 ? "0" : "") + String(rappel.minute))
                    .font(.title3.weight(.semibold)).monospacedDigit()
                Text(RappelPlanner.summary(rappel)).font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            Toggle("Actif", isOn: on).labelsHidden()
        }
        .contentShape(Rectangle())
    }
}

struct RappelEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var r: Rappel
    @State private var forever: Bool
    let onSave: (Rappel) -> Void

    init(rappel: Rappel, onSave: @escaping (Rappel) -> Void) {
        _r = State(initialValue: rappel)
        _forever = State(initialValue: rappel.end == nil)
        self.onSave = onSave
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
            Form {
                Section {
                    Picker("Type", selection: $r.kind) {
                        ForEach(RappelKind.allCases) { k in Text(k.label).tag(k) }
                    }
                    .pickerStyle(.segmented)
                }
                Section("Jours") {
                    HStack(spacing: 6) {
                        ForEach(1...7, id: \.self) { d in
                            let sel = r.days.contains(d)
                            Button {
                                if sel { r.days.removeAll { $0 == d } } else { r.days.append(d) }
                            } label: {
                                Text(RappelPlanner.dayLetters[d - 1])
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                    .background(Circle().fill(sel ? Color.accentColor : Color(.tertiarySystemFill)))
                                    .foregroundColor(sel ? Color.white : Color.primary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(RappelPlanner.dayNames[d - 1])
                            .accessibilityAddTraits(sel ? .isSelected : [])
                        }
                    }
                }
                Section {
                    DatePicker("Heure", selection: time, displayedComponents: .hourAndMinute)
                    Picker("Fréquence", selection: $r.everyWeeks) {
                        Text("Chaque semaine").tag(1)
                        Text("Toutes les 2 semaines").tag(2)
                        Text("Toutes les 3 semaines").tag(3)
                        Text("Toutes les 4 semaines").tag(4)
                    }
                }
                Section {
                    DatePicker("Début", selection: $r.start, displayedComponents: .date)
                    Toggle("Toujours", isOn: $forever)
                    if forever {
                        LabeledContent(L("Fin"), value: L("Jamais"))
                    } else {
                        DatePicker("Fin", selection: endDate, in: r.start..., displayedComponents: .date)
                    }
                } header: {
                    Text("Période")
                } footer: {
                    Text(forever ? L("Le rappel continue sans date d'arrêt.") : L("Le rappel s'arrête après la date de fin."))
                }
                Section {
                    Toggle("Rappel actif", isOn: $r.on)
                }
                Section("Prochains rappels") {
                    let next = RappelPlanner.occurrences(final, after: Date(), limit: 4)
                    if next.isEmpty {
                        Text("Aucun : choisis au moins un jour, ou vérifie les dates.").foregroundColor(.secondary)
                    }
                    ForEach(next, id: \.self) { d in
                        Text(d.formatted(.dateTime.weekday(.wide).day().month(.wide).hour().minute()))
                            .monospacedDigit()
                    }
                }
            }
            .navigationTitle(r.kind == .seance ? L("Rappel de séance") : L("Rappel de pesée"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        onSave(final)
                        dismiss()
                    }
                    .disabled(r.days.isEmpty)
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
