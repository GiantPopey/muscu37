import SwiftUI
import UIKit

extension Cote {
    var couleur: Color { self == .gauche ? T.accent : Color(hex: 0x2F6FDB) }
    var nom: String { self == .gauche ? L("Gauche") : L("Droite") }
}

/// « GAUCHE » en framboise, « DROITE » en bleu : le côté se voit sans lire
struct CotePastille: View {
    let cote: Cote
    let taille: CGFloat
    var body: some View {
        Text(cote.nom).font(.system(size: taille, weight: .heavy)).textCase(.uppercase).foregroundStyle(.white)
            .padding(.horizontal, taille * 0.6).padding(.vertical, taille * 0.18)
            .background(Capsule().fill(cote.couleur))
            .accessibilityIdentifier("cote")
    }
}

/// Mémo de la méthode, lisible en un coup d'œil
/// Durée de la séance depuis son début
struct SessionClock: View {
    @Environment(Store.self) private var store
    let dayId: String
    let week: String
    var tint = T.sub
    var icone = true
    var body: some View {
        if let start = store.draft(dayId, week).started {
            // Sans l'inactivité (séance restaurée plus tard)
            let coupe = store.draft(dayId, week).coupures.reduce(0) { $0 + $1.duree }
            TimelineView(.periodic(from: .now, by: 1)) { tl in
                HStack(spacing: 5) {
                    if icone { Image(systemName: "stopwatch") }
                    Text(hms(tl.date.timeIntervalSince(start) - coupe))
                }
                    .font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(tint)
            }
        }
    }
}

func hms(_ t: TimeInterval) -> String {
    let s = max(0, Int(t))
    let h = s / 3600, m = (s % 3600) / 60, r = s % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, r) : String(format: "%d:%02d", m, r)
}

struct MemoView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("La méthode 3/7").font(T.display(48)).textCase(.uppercase)
                    Text("Beaucoup de répétitions avec très peu de repos : plus de travail utile en moins de temps.")
                        .foregroundStyle(Color(hex: 0x3A3A3C))
                    card(L("1 · Un cycle 3/7")) {
                        HStack(alignment: .bottom, spacing: 10) {
                            ForEach([3, 4, 5, 6, 7], id: \.self) { n in
                                VStack(spacing: 4) {
                                    Text("\(n)").font(T.display(22))
                                    RoundedRectangle(cornerRadius: 8).fill(T.accent).frame(height: CGFloat(n * 12))
                                }
                            }
                        }
                        .frame(height: 120, alignment: .bottom)
                        Text("5 séries de **3, 4, 5, 6 puis 7** répétitions, **même charge**, **15 s** de repos (15 à 30 s aux fentes). Un côté à la fois : gauche, puis droite, puis repos.")
                    }
                    card(L("2 · Une étape superset")) {
                        ForEach(Array([(L("≈ 2 min"), L("Cycle 1 · exercice A"), 0), ("30 s", L("Change de poste"), 2), (L("≈ 2 min"), L("Cycle 1 · exercice B"), 1),
                                       ("30 s", L("Change de poste"), 2), (L("≈ 2 min"), L("Cycle 2 · exercice A"), 0), ("30 s", L("Change de poste"), 2),
                                       (L("≈ 2 min"), L("Cycle 2 · exercice B"), 1)].enumerated()), id: \.offset) { _, r in
                            HStack(spacing: 10) {
                                Text(r.0).font(.caption.bold()).foregroundStyle(T.sub).frame(width: 64, alignment: .trailing)
                                Text(r.1).font(.subheadline.bold())
                                    .padding(.horizontal, 12).padding(.vertical, 7)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(r.2 == 0 ? T.accentSoft : (r.2 == 1 ? T.ink : T.line)))
                                    .foregroundStyle(r.2 == 0 ? T.accentDark : (r.2 == 1 ? .white : Color(hex: 0x3A3A3C)))
                            }
                        }
                        Text("On alterne des **cycles complets**, jamais série par série. Le changement de poste sert de repos.")
                    }
                    card(L("3 · Quelle charge ?")) {
                        Text("≈ 70 % du max").font(T.display(36)).foregroundStyle(T.accent)
                        Text("Une charge que tu pourrais soulever **10 à 12 fois** d'affilée. La série de 7 doit être dure mais propre. Ton ressenti après chaque exercice aide l'app à ajuster.")
                    }
                    card(L("4 · L'étape Force")) {
                        Text("Un exercice lourd en début de séance. Le format alterne à chaque tour du programme (semaine A, puis semaine B) :")
                        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                            GridRow { cell("", true); cell(L("Haut"), true); cell(L("Bas"), true) }
                            GridRow { cell(L("Semaine A"), false, bold: true); cell("4 × 5", false, accent: true); cell("4 × 8", false) }
                            GridRow { cell(L("Semaine B"), false, bold: true); cell("4 × 8", false); cell("4 × 5", false, accent: true) }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    card(L("5 · Les repos")) {
                        ForEach(Array([(L("Entre deux séries 3/7"), "15 s"), (L("Superset, changement de poste"), "30 s"), (L("Un seul exercice, entre deux cycles"), L("2 min 30")),
                                 (L("Force, entre deux séries"), L("1 min 30 à 2 min 30"))].enumerated()), id: \.offset) { _, r in
                            HStack { Text(r.0); Spacer(); Text(r.1).bold().monospacedDigit() }
                            Divider()
                        }
                        Text("Le coach les chronomètre pour toi.").font(.footnote).foregroundStyle(T.sub)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Les règles d'or").font(.caption.weight(.heavy)).tracking(1.2).textCase(.uppercase).foregroundStyle(Color(hex: 0xFF8FA4))
                        ForEach([L("La technique avant la charge."),
                                 L("Pas d'échec volontaire : la dernière série est dure, pas ratée."),
                                 L("On ne monte pas chaque semaine : on monte quand c'est facile plusieurs fois."),
                                 L("Une douleur articulaire ? On saute l'exercice, sans culpabiliser.")], id: \.self) { r in
                            Label(r, systemImage: "checkmark").foregroundStyle(.white)
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 20).fill(T.ink))
                }
                .padding(16)
            }
            .background(T.bg)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fermer") { dismiss() } } }
        }
    }

    private func card<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).sectionLabel()
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(T.card))
    }

    private func cell(_ t: String, _ head: Bool, bold: Bool = false, accent: Bool = false) -> some View {
        Text(t).font(.subheadline.weight(head || bold || accent ? .heavy : .regular))
            .foregroundStyle(accent ? T.accent : T.ink)
            .frame(maxWidth: .infinity, minHeight: 38)
            .background(head ? T.line : T.card)
    }
}

/// Barre de progression de l'étape : noir = fini, rouge = en cours, clair = à faire ou sauté
struct StepProgressBar: View {
    @State private var engine = CoachEngine.shared
    /// Version fine pour la mini-barre (pas de zone de toucher)
    var compact = false
    var onPick: (Int) -> Void = { _ in }
    var body: some View {
        // Une case par série (les repos n'ont pas de case) : faite, en cours, à faire
        let works = engine.seriesIndices
        let current = engine.currentSeries, faites = engine.faites
        // Cardio : chaque morceau prend une largeur proportionnelle à sa durée (en minutes)
        let weight = { (i: Int) in CGFloat(engine.steps[i].isSegment ? max(1, engine.steps[i].secs / 60) : 1) }
        let total = works.map(weight).reduce(0, +)
        let gap: CGFloat = works.count > 16 ? 2 : 3
        GeometryReader { geo in HStack(spacing: gap) {
            ForEach(works, id: \.self) { i in
                Capsule()
                    .fill(color(i, current, faites))
                    .frame(height: compact ? 3 : (i == current ? 8 : 6))
                    .frame(width: max(2, (geo.size.width - gap * CGFloat(works.count - 1)) * weight(i) / max(total, 1)))
                    .frame(minHeight: compact ? 3 : 28)
                    .contentShape(Rectangle())
                    .onTapGesture { Haptics.tap(); onPick(i) }
                    .accessibilityElement()
                    .accessibilityLabel(engine.steps[i].warm ? Text("Échauffement") : Text(P.name(engine.steps[i].ex) + ", " + engine.steps[i].label))
                    .accessibilityValue(i == current ? Text("En cours") : (faites.contains(i) || (i < current && !engine.steps[i].work) ? Text("Faite") : Text("À faire")))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("serie-\(i)")
            }
        } }
        .frame(height: compact ? 3 : 28)
        .animation(.snappy, value: current)
    }

    /// Faite, en cours, à faire (ou sautée) ; en fractionné, la minute forte reste framboise et la facile encre
    private func color(_ i: Int, _ current: Int, _ faites: Set<Int>) -> Color {
        let s = engine.steps[i]
        guard s.isSegment else { return i == current ? T.accent : (faites.contains(i) || (s.warm && i < current) ? T.ink : Color(hex: 0xE4E4E0)) }
        return (engine.hot && !compact ? .white : (s.hard ? T.accent : T.ink)).opacity(i == current ? 1 : (i < current ? 0.25 : 0.45))
    }
}

/// Série touchée dans la barre : la consulter, y aller ou la refaire
struct SeriesSheet: View {
    @State private var engine = CoachEngine.shared
    @Environment(\.dismiss) private var dismiss
    let index: Int
    /// Depuis l'accueil : le coach s'ouvre une fois la feuille fermée
    var apres: () -> Void = {}
    var body: some View {
        let s = engine.steps.indices.contains(index) ? engine.steps[index] : nil
        let current = engine.currentSeries
        let faite = engine.faites.contains(index) || (index < current && s?.work != true)
        let redo = faite || (index == current && index == engine.at)
        VStack(alignment: .leading, spacing: 12) {
            if let s {
                let status: LocalizedStringKey = index == current ? "En cours" : (faite ? "Faite" : "À faire")
                Text(status)
                    .font(.caption.weight(.heavy)).textCase(.uppercase)
                    .foregroundStyle(index == current ? T.accent : (faite ? T.ok : T.sub))
                Text(s.warm ? s.label : P.name(s.ex)).font(T.display(30)).foregroundStyle(T.ink).lineLimit(2).minimumScaleFactor(0.7)
                if s.work || s.isSegment { Text(s.label).font(.headline).foregroundStyle(T.ink) }
                Spacer(minLength: 0)
                if redo {
                    // Recommencer cette série précisément : elle ne compte qu'une fois
                    Button { go() } label: { Label("Recommencer cette série", systemImage: "arrow.counterclockwise") }
                        .buttonStyle(PrimaryButton())
                        .accessibilityIdentifier("refaire-serie")
                } else {
                    Button { go() } label: { Label("Aller à cette série", systemImage: "arrow.right") }
                        .buttonStyle(PrimaryButton(color: T.ink))
                        .accessibilityIdentifier("aller-serie")
                }
            }
        }
        .padding(20)
    }

    private func go() {
        Haptics.tap()
        if index == engine.at { engine.restart() } else { engine.jump(to: index) }
        apres()
        dismiss()
    }
}
