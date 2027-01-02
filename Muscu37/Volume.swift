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

    /// Les sept groupes de la page, tous les muscles de `Anatomy.order` une seule fois
    static let groupes: [(id: String, nom: String, muscles: [String])] = [
        ("pectoraux", L("Pectoraux"), ["pec_haut", "pec_mil", "pec_bas"]), ("dos", L("Dos"), ["traps", "dorsaux", "lombaires"]),
        ("epaules", L("Épaules"), ["delt_ant", "delt_lat", "delt_post", "infra"]), ("bras", L("Bras"), ["biceps", "triceps", "avantbras"]),
        ("abdos", L("Abdos"), ["abdos", "obliques"]), ("jambes", L("Jambes"), ["fess_max", "fess_moy", "quad", "adducteurs", "ischios"]),
        ("mollets", L("Mollets"), ["mollets", "tibial", "peroniers"])]
}

/// Séries par muscle (planche 73) : sept groupes fermés, prévus par le programme, semaine A ou B ; toucher un groupe montre ses muscles
struct VolumePage: View {
    @Environment(Store.self) private var store
    @State private var week = Store.shared.week
    @State private var ouverts: Set<String> = []
    private static let orange = Color(hex: 0xB36B00)

    var body: some View {
        let lines = Dictionary(uniqueKeysWithValues: Volume.weekly(store.program, week: week).map { ($0.muscle, $0) })
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Segments(id: "volume-semaine", choix: [("A", L("Semaine A")), ("B", L("Semaine B"))], valeur: $week)
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(week == store.week ? L("Cette semaine") : String(localized: "Semaine \(week)")).font(.title3.weight(.heavy)).foregroundStyle(T.ink)
                        Text("Objectif : 10 séries par semaine pour chaque muscle").font(.subheadline).foregroundStyle(T.sub)
                    }
                    Spacer(minLength: 0)
                    Info("Séries par muscle", "Prévu par ton programme. Une série compte 1 pour un muscle principal et 0,5 pour un muscle en soutien ; un cycle 3/7 vaut 2 séries. Repère des études : 10 à 20 séries par muscle et par semaine, réparties sur au moins 2 séances.")
                        .padding(.trailing, 9).padding(.top, -4)
                }
                .padding(.top, 15).padding(.bottom, 12)
                VStack(spacing: 0) {
                    ForEach(Volume.groupes, id: \.id) { g in
                        groupe(g.id, g.nom, g.muscles.compactMap { lines[$0] })
                        if g.id != Volume.groupes.last?.id { T.line.frame(height: 1) }
                    }
                }
                .padding(.horizontal, 18).padding(.vertical, 2).card()
            }
            .padding(.horizontal, 20).padding(.top, 26).padding(.bottom, 20)
        }
        .pageProgres(L("Séries par muscle"))
    }

    @ViewBuilder private func groupe(_ id: String, _ nom: String, _ l: [Volume.Line]) -> some View {
        let ouvert = ouverts.contains(id), faibles = l.filter { $0.sets < Volume.low }.count
        Button { withAnimation(.snappy) { ouverts.formSymmetricDifference([id]) } } label: {
            HStack(spacing: 10) {
                Text(nom).font(.body.weight(ouvert ? .heavy : .semibold)).foregroundStyle(T.ink)
                Spacer(minLength: 0)
                Text(faibles == 0 ? L("Tout va bien") : String(localized: "\(faibles) à renforcer")).font(.subheadline.weight(.semibold)).foregroundStyle(faibles == 0 ? T.ok : Self.orange)
                Chevron().rotationEffect(.degrees(ouvert ? 90 : 0)).frame(width: 18)
            }
            .frame(minHeight: ouvert ? 50 : 57).contentShape(Rectangle())
        }
        .buttonStyle(Nu())
        .accessibilityValue(ouvert ? Text("Ouverte") : Text("Fermée")).accessibilityIdentifier("volume-" + id)
        if ouvert { VStack(spacing: 0) { ForEach(l) { muscle($0) } }.padding(.bottom, 6) }
    }

    private func muscle(_ l: Volume.Line) -> some View {
        let assez = l.sets >= Volume.low
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(Anatomy.portions[l.muscle] ?? l.muscle).fontWeight(.medium).foregroundStyle(T.ink)
                Spacer()
                Text("\(nf(l.sets)) séries").fontWeight(.semibold).monospacedDigit().foregroundStyle(assez ? T.ok : Self.orange)
            }
            .font(.subheadline)
            BarreFine(part: l.sets / Volume.high, couleur: assez ? T.ok : Color(hex: 0xDE8A00), trait: true)
        }
        .padding(.top, 8).padding(.bottom, 10)
        .accessibilityElement(children: .combine)
        // Dit par VoiceOver, sans surcharger la page
        .accessibilityHint(l.primaryDays > 0 ? String(localized: "Principal \(l.primaryDays) fois par semaine")
                           : l.anyDays == 0 ? L("Jamais travaillé") : l.anyDays == 1 ? L("Seulement en soutien, 1 séance") : String(localized: "Seulement en soutien, \(l.anyDays) séances"))
    }
}
