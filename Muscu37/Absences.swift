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

/// Vacances et blessures : en ce moment, prévues, passées
struct AbsencesView: View {
    @Environment(Store.self) private var store
    @State private var editing: Absence?

    var body: some View {
        let today = D.string(Date()), l = store.data.absences
        List {
            partie("En ce moment", l.filter { $0.contains(today) }, now: today)
            partie("Prévues", l.filter { $0.start > today }, now: today)
            partie("Passées", l.filter { $0.end < today }.reversed(), now: today)
            Section { EmptyView() } footer: {
                Text("Pendant une absence, ta flamme attend et aucune relance ne part.").font(.subheadline).foregroundStyle(T.sub)
            }
        }
        .pageReglages("Vacances ou blessure", ligne: 70)
        .boutonsDuBas {
            Button("Ajouter une absence") {
                editing = Absence(start: D.string(Date()), end: D.string(Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()), kind: "vacances")
            }
            .buttonStyle(PrimaryButton()).accessibilityIdentifier("ajouter-absence")
        }
        .sheet(item: $editing) { a in AbsenceEditor(absence: a, nouvelle: !store.data.absences.contains { $0.id == a.id }).environment(store) }
    }

    @ViewBuilder private func partie(_ titre: LocalizedStringKey, _ l: [Absence], now: String) -> some View {
        if !l.isEmpty {
            Section {
                ForEach(l) { a in
                    Button { editing = a } label: {
                        LigneReglage(titre: a.kind == "blessure" ? L("Blessure") : L("Vacances"), detail: a.contains(now) ? String(localized: "Jusqu'au \(Self.jour(a.end))") : Self.dates(a),
                                     icone: a.kind == "blessure" ? "bandage.fill" : "beach.umbrella.fill", fleche: true)
                    }
                    .swipeActions { Button("Supprimer", role: .destructive) { store.removeAbsence(a.id) } }
                }
            } header: { Text(titre).sectionLabel() }
            .lignes()
        }
    }

    static func jour(_ d: String) -> String { D.date(d).formatted(.dateTime.weekday(.wide).day().month(.wide)) }
    static func dates(_ a: Absence) -> String {
        let d = D.date(a.start)
        return (d..<max(d, D.date(a.end))).formatted(.interval.day().month(.wide))
    }
}

struct AbsenceEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var absence: Absence
    private let depart: Absence
    let nouvelle: Bool

    init(absence: Absence, nouvelle: Bool) {
        _absence = State(initialValue: absence)
        depart = absence
        self.nouvelle = nouvelle
    }

    /// Une absence passée se lit ou se supprime : ses dates ont déjà compté pour la flamme
    private var passee: Bool { !nouvelle && depart.end < D.string(Date()) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Type", selection: $absence.kind) {
                        Text("Vacances").tag("vacances")
                        Text("Blessure").tag("blessure")
                    }
                    .pickerStyle(.segmented).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                }
                .disabled(passee)
                Section { dates }.lignes().disabled(passee)
                Section {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(duree == 1 ? L("1 jour") : String(localized: "\(duree) jours")).fontWeight(.bold).foregroundStyle(T.ink)
                        Text(passee ? L("Ta flamme a attendu pendant cette absence.") : L("Ta flamme attend, aucune relance ne part. La veille, on te demande si c'est toujours prévu ; sans réponse, l'absence est maintenue."))
                            .font(.callout).foregroundStyle(T.sub)
                    }
                    .padding(.vertical, 4)
                }
            }
            .pageReglages("Absence")
            .boutonsDuBas {
                if !nouvelle {
                    Button { store.removeAbsence(absence.id); dismiss() } label: { Text("Supprimer").foregroundStyle(T.accent) }
                        .buttonStyle(SecondaryButton()).accessibilityIdentifier("supprimer-absence")
                }
                if !passee {
                    Button("Enregistrer") { store.saveAbsence(absence); Haptics.success(); dismiss() }
                        .buttonStyle(PrimaryButton()).accessibilityIdentifier("enregistrer-absence")
                }
            }
            .formulaire(modifie: absence != depart)
        }
    }

    private var duree: Int { (Calendar.current.dateComponents([.day], from: D.date(absence.start), to: D.date(absence.end)).day ?? 0) + 1 }

    @ViewBuilder private var dates: some View {
        // Une absence peut commencer au plus 2 jours dans le passé (une absence déjà enregistrée garde son début)
        let deuxJours = Calendar.current.date(byAdding: .day, value: -2, to: Calendar.current.startOfDay(for: Date())) ?? Date()
        let debutMin = min(nouvelle ? deuxJours : D.date(depart.start), deuxJours)
        DatePicker("Du", selection: Binding(get: { D.date(absence.start) }, set: {
            absence.start = D.string($0)
            if absence.end < absence.start { absence.end = absence.start }
        }), in: debutMin..., displayedComponents: .date)
        DatePicker("Au", selection: Binding(get: { D.date(absence.end) }, set: { absence.end = D.string($0) }),
                   in: D.date(absence.start)..., displayedComponents: .date)
    }
}
