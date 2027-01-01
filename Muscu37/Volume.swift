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

/// Séries par muscle : prévues par le programme, semaine A ou B
struct VolumePage: View {
    @Environment(Store.self) private var store
    @State private var week = Store.shared.week
    @State private var tous = false

    var body: some View {
        let lines = Volume.weekly(store.program, week: week)
        let shown = tous ? lines : lines.filter { $0.sets < Volume.low }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Picker("Semaine", selection: $week) {
                    Text("Semaine A").tag("A")
                    Text("Semaine B").tag("B")
                }
                .pickerStyle(.segmented)
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(week == store.week ? L("Cette semaine") : String(localized: "Semaine \(week)")).font(.title3.weight(.heavy)).foregroundStyle(T.ink)
                        Text("Le trait noir est l'objectif : 10 séries par semaine").font(.subheadline).foregroundStyle(T.sub)
                    }
                    Spacer(minLength: 0)
                    Info("Séries par muscle", "Prévu par ton programme. Une série compte 1 pour un muscle principal et 0,5 pour un muscle en soutien ; un cycle 3/7 vaut 2 séries. Repère des études : 10 à 20 séries par muscle et par semaine, réparties sur au moins 2 séances.")
                }
                .padding(.leading, 4)
                VStack(spacing: 0) {
                    if shown.isEmpty {
                        Text("Tous les muscles ont au moins 10 séries par semaine.").foregroundStyle(T.sub).padding(.vertical, 14)
                    }
                    ForEach(shown) { l in row(l); Divider() }
                    Button { withAnimation(.snappy) { tous.toggle() } } label: {
                        Text(tous ? L("Voir seulement les muscles à renforcer") : L("Voir tous les muscles")).font(.callout.weight(.semibold)).foregroundStyle(T.ink)
                            .frame(maxWidth: .infinity, minHeight: 52).contentShape(Rectangle())
                    }
                    .buttonStyle(Nu())
                    .accessibilityIdentifier("volume-tous")
                }
                .padding(.horizontal, 18).padding(.top, 4).card()
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .pageProgres(L("Séries par muscle"))
    }

    private func row(_ l: Volume.Line) -> some View {
        let color: Color = l.sets < Volume.low ? Color(hex: 0xDE8A00) : (l.sets <= Volume.high ? T.ok : T.accent)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(Anatomy.portions[l.muscle] ?? l.muscle).foregroundStyle(T.ink)
                Spacer()
                Text("\(nf(l.sets)) séries").monospacedDigit().foregroundStyle(color)
            }
            .font(.callout.weight(.semibold))
            BarreFine(part: l.sets / Volume.high, couleur: color, trait: true)
            Text(l.primaryDays == 0
                 ? (l.anyDays == 0 ? L("Jamais travaillé") : (l.anyDays == 1 ? L("Seulement en soutien, 1 séance") : String(localized: "Seulement en soutien, \(l.anyDays) séances")))
                 : String(localized: "Principal \(l.primaryDays) fois par semaine"))
                .font(.caption).foregroundStyle(l.primaryDays >= 2 ? T.sub : T.part)
        }
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }
}
