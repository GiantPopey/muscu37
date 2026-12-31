import SwiftUI
import UIKit

extension Cote {
    var couleur: Color { self == .gauche ? T.accent : Color(hex: 0x2F6FDB) }
    var nom: String { self == .gauche ? L("Gauche") : L("Droite") }
}

/// « Gauche » en framboise, « Droite » en bleu : le côté se voit sans lire
struct CotePastille: View {
    let cote: Cote
    let taille: CGFloat
    var body: some View {
        Text(cote.nom).font(.system(size: taille, weight: .heavy)).foregroundStyle(.white).lineLimit(1)
            .padding(.horizontal, taille * 0.7).padding(.vertical, taille * 0.18)
            .background(Capsule().fill(cote.couleur))
            .accessibilityIdentifier("cote")
    }
}

/// Durée de la séance depuis son début
struct SessionClock: View {
    @Environment(Store.self) private var store
    let dayId: String
    let week: String
    var tint = T.sub
    var gras = false
    var body: some View {
        if let start = store.draft(dayId, week).started {
            // Sans l'inactivité (séance restaurée plus tard)
            let coupe = store.draft(dayId, week).coupures.reduce(0) { $0 + $1.duree }
            TimelineView(.periodic(from: .now, by: 1)) { tl in
                Text(hms(tl.date.timeIntervalSince(start) - coupe))
                    .font((gras ? Font.subheadline.weight(.bold) : .footnote).monospacedDigit()).foregroundStyle(tint).lineLimit(1).fixedSize()
            }
        }
    }
}

func hms(_ t: TimeInterval) -> String {
    let s = max(0, Int(t))
    let h = s / 3600, m = (s % 3600) / 60, r = s % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, r) : String(format: "%d:%02d", m, r)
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
                    .frame(height: compact ? 3 : 6)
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
        // Mini-barre noire : le fini en gris clair
        let fini = compact ? Color(hex: 0xC9C9CE) : T.ink, reste = compact ? Color.white.opacity(0.22) : Color(hex: 0xD4D5CF)
        guard s.isSegment else { return i == current ? T.accent : (faites.contains(i) || (s.warm && i < current) ? fini : reste) }
        if compact { return i == current ? T.accent : i < current ? fini : reste }
        return (engine.hot ? .white : (s.hard || engine.steps.count == 1 ? T.accent : T.ink)).opacity(i == current ? 1 : (i < current ? 0.25 : 0.45))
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
        VStack(alignment: .leading, spacing: 4) {
            if engine.steps.indices.contains(index) {
                let s = engine.steps[index]
                etat(s)
                Text(s.warm ? s.label : P.name(s.ex)).font(.title.weight(.heavy)).foregroundStyle(T.ink).lineLimit(2).minimumScaleFactor(0.6)
                if s.work || s.isSegment {
                    Text(detail(s)).font(.headline.weight(.medium)).foregroundStyle(T.sub).lineLimit(2).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 8)
                bouton(refaire: faite(s) || (enCours && index == engine.at))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal, 20).padding(.top, 30).padding(.bottom, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(T.bg)
        .presentationDragIndicator(.visible)
    }

    private var enCours: Bool { index == engine.currentSeries }
    private func faite(_ s: Step) -> Bool { engine.faites.contains(index) || (index < engine.currentSeries && !s.work) }

    private func etat(_ s: Step) -> some View {
        let fini = faite(s)
        let titre: LocalizedStringKey = enCours ? "En cours" : fini ? "Faite" : "À faire"
        let couleur: Color = enCours ? T.accent : fini ? T.ok : T.sub
        return Text(titre).font(.subheadline.weight(.bold)).foregroundStyle(couleur)
    }

    /// « 5 répétitions · 7,5 kg »
    private func detail(_ s: Step) -> String {
        let texte = s.court ?? s.label
        guard engine.seCharge(s), let kg = engine.charge(s) else { return texte }
        return texte + " · " + nf(kg) + " kg"
    }

    @ViewBuilder private func bouton(refaire: Bool) -> some View {
        if refaire {
            Button { go() } label: { Label("Recommencer cette série", systemImage: "arrow.counterclockwise") }
                .buttonStyle(PrimaryButton(color: T.ink)).accessibilityIdentifier("refaire-serie")
            Text("Elle ne compte qu'une fois").font(.subheadline).foregroundStyle(T.sub).frame(maxWidth: .infinity).padding(.top, 4)
        } else {
            Button { go() } label: { Label("Aller à cette série", systemImage: "arrow.right") }
                .buttonStyle(PrimaryButton(color: T.ink)).accessibilityIdentifier("aller-serie")
        }
    }

    private func go() {
        Haptics.tap()
        if index == engine.at { engine.restart() } else { engine.jump(to: index) }
        apres()
        dismiss()
    }
}
