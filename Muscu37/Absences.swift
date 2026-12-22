import SwiftUI
import UserNotifications

/// Vacances et blessures : la veille du début, une notification demande de confirmer.
/// Sans réponse, l'absence est maintenue.
enum Absences {
    static let prefix = "absence-"
    static let category = "absence"

    static func reschedule(_ store: Store, now: Date = Date()) {
        guard !Store.isUITest else { return }
        let center = UNUserNotificationCenter.current()
        let list = store.data.absences
        center.getPendingNotificationRequests { pending in
            center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
            let cal = Calendar.current
            for a in list {
                guard let eve = cal.date(byAdding: .day, value: -1, to: D.date(a.start)),
                      let fire = cal.date(bySettingHour: 18, minute: 30, second: 0, of: eve), fire > now else { continue }
                let what = a.kind == "blessure" ? String(localized: "Ta pause blessure") : String(localized: "Tes vacances")
                let c = UNMutableNotificationContent()
                c.title = String(localized: "\(what) commence demain")
                c.body = String(localized: "Toujours d'actualité ? Sans réponse, la pause est maintenue jusqu'au \(D.label(a.end)).")
                c.sound = Prefs.sound ? .default : nil
                c.categoryIdentifier = category
                let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                center.add(UNNotificationRequest(identifier: prefix + a.id, content: c,
                                                 trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
            }
        }
    }

    static var actions: UNNotificationCategory {
        UNNotificationCategory(identifier: category, actions: [
            UNNotificationAction(identifier: "oui", title: String(localized: "Oui, toujours"), options: []),
            UNNotificationAction(identifier: "non", title: String(localized: "Non, annuler la pause"), options: [.destructive])
        ], intentIdentifiers: [], options: [])
    }
}

/// Liste des absences prévues ou en cours
struct AbsencesView: View {
    @Environment(Store.self) private var store
    @State private var editing: Absence?

    var body: some View {
        List {
            Section {
                Button { editing = Absence(start: D.string(Date()), end: D.string(Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()), kind: "vacances") } label: {
                    Label("Ajouter une absence", systemImage: "plus.circle.fill").font(.headline)
                }
                .accessibilityIdentifier("ajouter-absence")
            } footer: {
                Text("Pendant une absence : aucun message de relance. La veille du début, une notification te demande de confirmer ; sans réponse, la pause est maintenue.")
            }
            let today = D.string(Date())
            let list = store.data.absences.filter { $0.end >= today }
            if !list.isEmpty {
                Section("Prévues et en cours") {
                    ForEach(list) { a in
                        Button { editing = a } label: { row(a, now: today) }
                            .foregroundStyle(T.ink)
                            .swipeActions { Button("Supprimer", role: .destructive) { store.removeAbsence(a.id) } }
                    }
                }
            }
            let past = store.data.absences.filter { $0.end < today }
            if !past.isEmpty {
                Section("Passées") {
                    ForEach(past.reversed()) { a in
                        row(a, now: today).swipeActions { Button("Supprimer", role: .destructive) { store.removeAbsence(a.id) } }
                    }
                }
            }
        }
        .navigationTitle("Absences")
        .sheet(item: $editing) { a in AbsenceEditor(absence: a).environment(store).presentationDetents([.medium, .large]) }
    }

    private func row(_ a: Absence, now: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: a.kind == "blessure" ? "bandage.fill" : "beach.umbrella.fill")
                .foregroundStyle(T.accent).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(a.kind == "blessure" ? "Blessure" : "Vacances").font(.headline)
                Text("\(D.label(a.start)) → \(D.label(a.end))").font(.subheadline).foregroundStyle(T.sub)
            }
            Spacer()
            if a.contains(now) { Text("En cours").font(.caption.weight(.heavy)).foregroundStyle(T.accent) }
        }
    }
}

struct AbsenceEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var absence: Absence

    var body: some View {
        NavigationStack {
            Form {
                Picker("Type", selection: $absence.kind) {
                    Label("Vacances", systemImage: "beach.umbrella.fill").tag("vacances")
                    Label("Blessure", systemImage: "bandage.fill").tag("blessure")
                }
                .pickerStyle(.segmented)
                // Une absence peut commencer au plus 2 jours dans le passé (une absence déjà enregistrée garde son début)
                let deuxJours = Calendar.current.date(byAdding: .day, value: -2, to: Calendar.current.startOfDay(for: Date())) ?? Date()
                let debutMin = min(store.data.absences.first { $0.id == absence.id }.map { D.date($0.start) } ?? deuxJours, deuxJours)
                DatePicker("Du", selection: Binding(get: { D.date(absence.start) }, set: {
                    absence.start = D.string($0)
                    if absence.end < absence.start { absence.end = absence.start }
                }), in: debutMin..., displayedComponents: .date)
                DatePicker("Au", selection: Binding(get: { D.date(absence.end) }, set: { absence.end = D.string($0) }),
                           in: D.date(absence.start)..., displayedComponents: .date)
            }
            .navigationTitle("Absence").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { store.saveAbsence(absence); Haptics.success(); dismiss() }
                        .accessibilityIdentifier("enregistrer-absence")
                }
            }
        }
    }
}
