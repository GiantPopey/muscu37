import SwiftUI

/// Muscles travaillés par exercice : planche anatomique (homme ou femme) avec les portions colorées.
enum Anatomy {
    static let portions: [String: String] = [
        "pec_haut": String(localized: "Pectoral, faisceau haut (claviculaire)"),
        "pec_mil": String(localized: "Pectoral, faisceau milieu (sternal)"),
        "pec_bas": String(localized: "Pectoral, faisceau bas (abdominal)"),
        "delt_ant": String(localized: "Deltoïde avant"),
        "delt_lat": String(localized: "Deltoïde côté"),
        "delt_post": String(localized: "Deltoïde arrière"),
        "biceps": String(localized: "Biceps"),
        "triceps": String(localized: "Triceps"),
        "avantbras": String(localized: "Avant-bras"),
        "traps": String(localized: "Trapèzes"),
        "infra": String(localized: "Coiffe des rotateurs (infra-épineux)"),
        "dorsaux": String(localized: "Grand dorsal"),
        "lombaires": String(localized: "Lombaires"),
        "abdos": String(localized: "Grand droit de l'abdomen"),
        "obliques": String(localized: "Obliques"),
        "fess_max": String(localized: "Grand fessier"),
        "fess_moy": String(localized: "Moyen fessier"),
        "quad": String(localized: "Quadriceps"),
        "adducteurs": String(localized: "Adducteurs"),
        "ischios": String(localized: "Ischio-jambiers"),
        "mollets": String(localized: "Mollets")
    ]

    /// Exercice → (muscles principaux, muscles en soutien)
    static let map: [String: ([String], [String])] = [
        "devInc": (["pec_haut"], ["pec_mil", "delt_ant", "triceps"]),
        "pouHaut": (["dorsaux"], ["biceps", "delt_post", "traps"]),
        "devMach": (["pec_mil"], ["pec_haut", "pec_bas", "delt_ant", "triceps"]),
        "rowing": (["traps", "dorsaux", "delt_post"], ["biceps", "infra"]),
        "poulPecs": (["pec_mil", "pec_bas"], ["pec_haut", "delt_ant"]),
        "biceps": (["biceps"], ["avantbras"]),
        "elevLat": (["delt_lat"], ["traps", "delt_ant"]),
        "triceps": (["triceps"], ["avantbras"]),
        "poulAbdos": (["abdos"], ["obliques"]),
        "releves": (["abdos"], ["obliques"]),
        "shrugs": (["traps"], ["avantbras"]),
        "machAbdos": (["abdos"], ["obliques"]),
        "squat": (["quad", "fess_max"], ["lombaires", "ischios"]),
        "legExt": (["quad"], []),
        "legCurl": (["ischios"], ["mollets"]),
        "poulFess": (["fess_max", "fess_moy"], ["ischios"]),
        "mollets": (["mollets"], []),
        "basDos": (["lombaires"], ["fess_max", "ischios"]),
        "devEp": (["delt_ant", "delt_lat"], ["triceps", "traps"]),
        "machEp": (["delt_lat"], ["delt_ant", "traps"]),
        "facePull": (["delt_post", "infra"], ["traps"]),
        "rdl": (["ischios", "fess_max"], ["lombaires", "avantbras"]),
        "presse": (["quad", "fess_max"], ["ischios"]),
        "hipThrust": (["fess_max"], ["ischios", "fess_moy"]),
        "avantBras": (["avantbras"], [])
    ]

    static func known(_ ex: String) -> Bool { map[ex] != nil }

    /// Groupes musculaires, dans l'ordre d'affichage (haut du corps puis bas)
    static let order = ["pec_haut", "pec_mil", "pec_bas", "delt_ant", "delt_lat", "delt_post", "traps", "dorsaux", "infra",
                        "biceps", "triceps", "avantbras", "abdos", "obliques", "lombaires", "fess_max", "fess_moy",
                        "quad", "adducteurs", "ischios", "mollets"]

    /// Noms courts pour les étiquettes (plusieurs portions → un seul muscle)
    static let family: [String: String] = [
        "pec_haut": String(localized: "Pectoraux"), "pec_mil": String(localized: "Pectoraux"), "pec_bas": String(localized: "Pectoraux"),
        "delt_ant": String(localized: "Épaules"), "delt_lat": String(localized: "Épaules"), "delt_post": String(localized: "Épaules"),
        "traps": String(localized: "Trapèzes"), "dorsaux": String(localized: "Grand dorsal"), "infra": String(localized: "Coiffe des rotateurs"),
        "biceps": String(localized: "Biceps"), "triceps": String(localized: "Triceps"), "avantbras": String(localized: "Avant-bras"),
        "abdos": String(localized: "Abdos"), "obliques": String(localized: "Obliques"), "lombaires": String(localized: "Lombaires"),
        "fess_max": String(localized: "Fessiers"), "fess_moy": String(localized: "Fessiers"), "quad": String(localized: "Quadriceps"),
        "adducteurs": String(localized: "Adducteurs"), "ischios": String(localized: "Ischio-jambiers"), "mollets": String(localized: "Mollets")
    ]

    /// Muscles de plusieurs exercices : principaux, puis en soutien (sans ceux déjà principaux)
    static func muscles(_ exs: [String]) -> (primary: [String], support: [String]) {
        var p = Set<String>(), s = Set<String>()
        for e in exs { if let m = map[e] { p.formUnion(m.0); s.formUnion(m.1) } }
        s.subtract(p)
        return (order.filter(p.contains), order.filter(s.contains))
    }

    /// Noms courts sans doublon, dans l'ordre
    static func families(_ groups: [String]) -> [String] {
        var seen = Set<String>(), out: [String] = []
        for g in groups { if let f = family[g], seen.insert(f).inserted { out.append(f) } }
        return out
    }
}

/// Face et dos d'un coup d'œil : muscles principaux en framboise, muscles en soutien en rose
struct MuscleBoard: View {
    @Environment(Store.self) private var store
    let primary: [String]
    let support: [String]
    var body: some View {
        let sx = store.data.profile.sex == "f" ? "f" : "h"
        ZStack {
            Image("anat_fb_\(sx)").resizable().scaledToFit()
            ForEach(support, id: \.self) { g in
                Image("mg_\(sx)_\(g)").resizable().renderingMode(.template).scaledToFit().foregroundStyle(Color(hex: 0xF59AAE))
            }
            ForEach(primary, id: \.self) { g in
                Image("mg_\(sx)_\(g)").resizable().renderingMode(.template).scaledToFit().foregroundStyle(Color(hex: 0xD7193F))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Muscles travaillés : \(Anatomy.families(primary).joined(separator: ", "))"))
    }
}

/// Légende et étiquettes des muscles
struct MuscleChips: View {
    let primary: [String]
    let support: [String]
    var missed: [String] = []
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Label { Text("Principal") } icon: { Circle().fill(Color(hex: 0xD7193F)).frame(width: 10, height: 10) }
                Label { Text("En soutien") } icon: { Circle().fill(Color(hex: 0xF59AAE)).frame(width: 10, height: 10) }
            }
            .font(.caption.weight(.semibold)).foregroundStyle(T.sub)
            ChipFlow(items: Anatomy.families(primary).map { ($0, 0) } + Anatomy.families(support).filter { !Anatomy.families(primary).contains($0) }.map { ($0, 1) })
            if !missed.isEmpty {
                Text("Pas fait aujourd'hui").sectionLabel().padding(.top, 4)
                ChipFlow(items: Anatomy.families(missed).map { ($0, 2) })
            }
        }
    }
}

/// Étiquettes qui passent à la ligne
struct ChipFlow: View {
    let items: [(String, Int)]
    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, it in
                Text(it.0)
                    .font(.caption.weight(.semibold))
                    .strikethrough(it.1 == 2)
                    .padding(.horizontal, 9).padding(.vertical, 5)
                    .background(Capsule().fill(it.1 == 0 ? Color(hex: 0xC8313F) : it.1 == 1 ? Color(hex: 0xF7C9D3) : Color(hex: 0xECECEA)))
                    .foregroundStyle(it.1 == 0 ? .white : it.1 == 1 ? Color(hex: 0x8A1A2B) : T.sub)
            }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > w && x > 0 { x = 0; y += line + spacing; line = 0 }
            x += s.width + spacing; line = max(line, s.height)
        }
        return CGSize(width: w, height: y + line)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, line: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > bounds.maxX && x > bounds.minX { x = bounds.minX; y += line + spacing; line = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing; line = max(line, s.height)
        }
    }
}

/// Muscles de la séance du jour (ouvert depuis la ligne « Muscles du jour »)
struct DayMusclesSheet: View {
    @Environment(Store.self) private var store
    let dayId: String
    let week: String
    var body: some View {
        let day = P.day(dayId)
        let d = store.draft(dayId, week)
        let m = Anatomy.muscles(day.blocks(week).flatMap(\.ex).map { store.actual($0, d) })
        MusclesDetailSheet(title: L("Muscles du jour"), subtitle: day.titleL + " · " + L("Semaine \(week)"), primary: m.primary, support: m.support)
    }
}

/// Ligne repliée « Muscles … › » : l'image ne s'affiche qu'au toucher
struct MusclesRow: View {
    @Environment(Store.self) private var store
    let title: String
    let primary: [String]
    let support: [String]
    var missed: [String] = []
    @State private var open = false
    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "figure.arms.open").font(.headline).foregroundStyle(T.accent)
                    .frame(width: 40, height: 40).background(Circle().fill(T.accentSoft))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(T.ink)
                    Text(Anatomy.families(primary).joined(separator: ", ")).font(.caption).foregroundStyle(T.sub).lineLimit(2)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(T.sub)
            }
            .padding(14).card()
        }
        .buttonStyle(.plain)
        .accessibilityHint("Affiche les muscles de face et de dos")
        .sheet(isPresented: $open) {
            MusclesDetailSheet(title: title, primary: primary, support: support, missed: missed)
                .environment(store).presentationDetents([.large])
        }
    }
}

/// Détail : face et dos, légende et étiquettes
struct MusclesDetailSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let title: String
    var subtitle: String? = nil
    let primary: [String]
    let support: [String]
    var missed: [String] = []
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let subtitle { Text(subtitle).sectionLabel() }
                    MuscleBoard(primary: primary, support: support).frame(maxHeight: 420).frame(maxWidth: .infinity)
                    MuscleChips(primary: primary, support: support, missed: missed)
                }
                .padding(16)
            }
            .background(T.bg)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fermer") { dismiss() } } }
        }
    }
}
