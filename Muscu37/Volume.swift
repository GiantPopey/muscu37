import SwiftUI

/// Volume d'entraînement par muscle et par semaine, prévu par le programme.
/// Méthode « fractionnelle » (Pelland et coll., 2024) : une série compte 1 pour un muscle principal, 0,5 pour un muscle en soutien.
/// Une semaine = un tour du programme (les 4 séances), avec le format de la semaine A ou B.
enum Volume {
    /// Séries équivalentes d'un exercice dans une étape : un cycle 3/7 (25 répétitions) compte pour 2 séries,
    /// soit 4 pour les 2 cycles ; Force : 4 séries ; Classique : ses séries.
    static func sets(_ b: Block) -> Double {
        switch b.kind {
        case .k37: return 4
        case .heavy: return 4
        case .classic: return Double(b.sets)
        case .cardio: return 0
        }
    }

    struct Line: Identifiable, Equatable {
        var id: String { muscle }
        var muscle: String
        /// Séries par semaine (fractionnelles)
        var sets: Double
        /// Séances de la semaine où le muscle est principal
        var primaryDays: Int
        /// Séances où il travaille, principal ou en soutien
        var anyDays: Int
    }

    static func weekly(_ days: [Day], week: String) -> [Line] {
        var sets: [String: Double] = [:], prim: [String: Set<String>] = [:], any: [String: Set<String>] = [:]
        for d in days {
            for b in d.plan where (b.week == nil || b.week == week) && b.only == nil && !b.ex.isEmpty && b.kind != .cardio {
                let n = Volume.sets(b)
                for x in b.ex {
                    guard let m = Anatomy.map[x] else { continue }
                    for p in m.0 { sets[p, default: 0] += n; prim[p, default: []].insert(d.id); any[p, default: []].insert(d.id) }
                    for s in m.1 where !m.0.contains(s) { sets[s, default: 0] += n * 0.5; any[s, default: []].insert(d.id) }
                }
            }
        }
        return Anatomy.order.map { Line(muscle: $0, sets: sets[$0] ?? 0, primaryDays: prim[$0]?.count ?? 0, anyDays: any[$0]?.count ?? 0) }
    }

    /// Repère des études : environ 10 à 20 séries par muscle et par semaine pour la prise de muscle
    static let low = 10.0, high = 20.0
}

/// Section « Volume prévu par muscle » de Progrès : barres par muscle, zone 10–20 séries
struct VolumeSection: View {
    @Environment(Store.self) private var store
    @State private var week = Store.shared.week
    @State private var expanded = false

    var body: some View {
        let lines = Volume.weekly(store.program, week: week)
        let shown = expanded ? lines : lines.filter { $0.sets < Volume.low }
        Section {
            Picker("Semaine", selection: $week) {
                Text("Semaine A").tag("A")
                Text("Semaine B").tag("B")
            }
            .pickerStyle(.segmented)
            if shown.isEmpty {
                Text("Tous les muscles ont au moins 10 séries par semaine.").foregroundStyle(T.sub)
            }
            ForEach(shown) { l in row(l) }
            Button(expanded ? L("Voir seulement les muscles à renforcer") : L("Voir tous les muscles")) {
                withAnimation(.snappy) { expanded.toggle() }
            }
            .font(.subheadline.bold())
            .accessibilityIdentifier("volume-tous")
        } header: {
            Text("Volume prévu par muscle · séries par semaine")
        } footer: {
            Text("Prévu par ton programme. Une série compte 1 pour un muscle principal et 0,5 pour un muscle en soutien ; un cycle 3/7 vaut 2 séries. Repère des études : 10 à 20 séries par muscle et par semaine, réparties sur au moins 2 séances.")
        }
    }

    private func row(_ l: Volume.Line) -> some View {
        let color: Color = l.sets < Volume.low ? Color(hex: 0xE08A00) : (l.sets <= Volume.high ? T.ok : T.accent)
        let label = Anatomy.portions[l.muscle] ?? l.muscle
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label).font(.subheadline.weight(.semibold)).lineLimit(2)
                Spacer()
                Text(nf(l.sets)).font(.subheadline.weight(.heavy).monospacedDigit()).foregroundStyle(color)
            }
            GeometryReader { g in
                let w = g.size.width, scale = w / 30
                ZStack(alignment: .leading) {
                    Capsule().fill(T.line)
                    // Zone conseillée 10–20 séries
                    Rectangle().fill(T.okSoft).frame(width: (Volume.high - Volume.low) * scale).offset(x: Volume.low * scale)
                    Capsule().fill(color).frame(width: max(4, min(l.sets, 30) * scale))
                }
            }
            .frame(height: 8)
            .accessibilityHidden(true)
            Text(l.primaryDays == 0
                 ? (l.anyDays == 0 ? L("Jamais travaillé") : (l.anyDays == 1 ? L("Seulement en soutien, 1 séance") : String(localized: "Seulement en soutien, \(l.anyDays) séances")))
                 : String(localized: "Principal \(l.primaryDays) fois par semaine"))
                .font(.caption).foregroundStyle(l.primaryDays >= 2 ? T.sub : Color(hex: 0x8A5A00))
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// Section « Cardio de la semaine » : minutes lues dans Santé (Strava, Forme…), objectif de l'OMS 150 min
struct CardioSection: View {
    @Environment(Store.self) private var store
    @State private var minutes: Double?
    struct Item: Identifiable { var id: String { name }; var name: String; var minutes: Double }
    @State private var byType: [Item] = []

    var body: some View {
        let app = Series.cardioApp(store.data.logs)
        Section {
            if let sante = minutes {
                // Vélo de l'app : le fractionné compte double (règle de l'OMS : 1 min intense = 2 min modérées)
                let m = sante + app.tranquille + 2 * app.fractionne
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(Int(m.rounded()))").font(.largeTitle.bold()).monospacedDigit()
                    Text("/ 150 min").font(.headline).foregroundStyle(T.sub)
                }
                ProgressView(value: min(m / 150, 1)).tint(m >= 150 ? T.ok : T.accent)
                if app.tranquille > 0 {
                    HStack { Text("Vélo · Muscu 3/7"); Spacer(); Text("\(Int(app.tranquille)) min").monospacedDigit().foregroundStyle(T.sub) }
                        .font(.subheadline)
                }
                if app.fractionne > 0 {
                    HStack {
                        Text("Vélo fractionné · Muscu 3/7"); Spacer()
                        Text("\(Int(app.fractionne)) min, comptées \(Int(2 * app.fractionne))").monospacedDigit().foregroundStyle(T.sub)
                    }
                    .font(.subheadline)
                }
                ForEach(byType) { t in
                    HStack { Text(t.name); Spacer(); Text("\(Int(t.minutes.rounded())) min").monospacedDigit().foregroundStyle(T.sub) }
                        .font(.subheadline)
                }
                if byType.isEmpty && app.tranquille + app.fractionne == 0 { Text("Aucune activité cardio cette semaine.").foregroundStyle(T.sub) }
                let ignored = Series.cardioIgnored(store.data.logs)
                if ignored > 0 {
                    Text("\(ignored) vélo(s) non compté(s) : validé trop vite, sans minutes notées.").font(.footnote).foregroundStyle(T.accent)
                }
            } else {
                Text("Lecture de Santé…").foregroundStyle(T.sub)
            }
        } header: {
            Text("Cardio de la semaine")
        } footer: {
            Text("Depuis lundi : le vélo des séances, puis course, vélo, rameur, marche, natation… enregistrés dans Santé (par Strava ou Forme). L'OMS conseille 150 à 300 minutes d'activité modérée par semaine ; une minute intense compte double.")
        }
        .task {
            let r = Sante.enabled ? await Sante.shared.cardioThisWeek() : (total: 0.0, byType: [(String, Double)]())
            minutes = r.total
            byType = r.byType.map { Item(name: $0.0, minutes: $0.1) }
        }
    }
}
