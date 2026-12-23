import SwiftUI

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
                Text("Non fait").sectionLabel().padding(.top, 4)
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
        let exs = day.blocks(week).flatMap(\.ex).map { store.actual($0, d) }
        let m = Anatomy.muscles(exs)
        MusclesDetailSheet(title: L("Muscles du jour"), subtitle: day.titleL + " · " + L("Semaine \(week)"), primary: m.primary, support: m.support, cardio: Anatomy.cardio(exs))
    }
}

/// Ligne repliée « Muscles … › » : l'image ne s'affiche qu'au toucher
struct MusclesRow: View {
    @Environment(Store.self) private var store
    let title: String
    let primary: [String]
    let support: [String]
    var missed: [String] = []
    var cardio = false
    @State private var open = false
    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "figure.arms.open").font(.headline).foregroundStyle(T.accent)
                    .frame(width: 40, height: 40).background(Circle().fill(T.accentSoft))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(T.ink)
                    Text((Anatomy.families(primary) + (cardio ? [L("Cœur et poumons")] : [])).joined(separator: ", ")).font(.caption).foregroundStyle(T.sub).lineLimit(2)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(T.sub)
            }
            .padding(14).card()
        }
        .buttonStyle(.plain)
        .accessibilityHint("Affiche les muscles de face et de dos")
        .sheet(isPresented: $open) {
            MusclesDetailSheet(title: title, primary: primary, support: support, missed: missed, cardio: cardio)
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
    var cardio = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let subtitle { Text(subtitle).sectionLabel() }
                    if !primary.isEmpty || !support.isEmpty {
                        MuscleBoard(primary: primary, support: support).frame(maxHeight: 420).frame(maxWidth: .infinity)
                        MuscleChips(primary: primary, support: support, missed: missed)
                    }
                    if cardio { CardioCard() }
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

/// Le vélo : du cardio, pas de prise de muscle. Cœur qui bat (≈ 72/min), poumons qui respirent (4 s) ;
/// immobile sous « Réduire les animations ». Deux calques : `cardio_base` (tout) et `cardio_coeur` (le cœur seul).
struct CardioCard: View {
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        VStack(spacing: 10) {
            TimelineView(.animation(paused: still)) { tl in
                let t = still ? 0 : tl.date.timeIntervalSinceReferenceDate
                let br = 0.06 * (0.5 - 0.5 * cos(2 * .pi * t / 4))
                let ph = (t * 1.2).truncatingRemainder(dividingBy: 1)
                let beat = 0.06 * max(exp(-pow((ph - 0.08) / 0.05, 2)), 0.6 * exp(-pow((ph - 0.25) / 0.05, 2)))
                ZStack {
                    Image("cardio_base").resizable().scaledToFit()
                    Image("cardio_coeur").resizable().scaledToFit().scaleEffect(1 + beat, anchor: UnitPoint(x: 0.6, y: 0.484))
                }
                .scaleEffect(x: 1 + br * 0.6, y: 1 + br, anchor: .bottom)
            }
            .frame(maxHeight: 260)
            .accessibilityHidden(true)
            HStack(spacing: 12) {
                Image(systemName: "heart.fill").font(.title2).foregroundStyle(T.accent)
                    .frame(width: 48, height: 48).background(Circle().fill(T.accentSoft))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Cardio : cœur et poumons").font(.headline).foregroundStyle(T.ink)
                    Text("Le vélo entretient l'endurance ; il ne fait pas prendre de muscle aux jambes.").font(.caption).foregroundStyle(T.sub)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14).card()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cardio-coeur-poumons")
    }
}

/// Fiche d'un exercice (ouverte depuis le coach) : animation, puis muscles de face et de dos
struct MuscleSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let ex: String
    var body: some View {
        let m = Anatomy.muscles([ex])
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if ExerciseAnimation.available(ex) {
                        ExerciseAnimation(ex: ex).frame(height: 200).frame(maxWidth: .infinity)
                    }
                    if Anatomy.cardio([ex]) { CardioCard() } else {
                        MuscleBoard(primary: m.primary, support: m.support).frame(maxHeight: 420).frame(maxWidth: .infinity)
                        MuscleChips(primary: m.primary, support: m.support)
                    }
                }
                .padding(16)
            }
            .background(T.bg)
            .navigationTitle(P.name(ex))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fermer") { dismiss() } } }
        }
    }
}

// MARK: Animation de l'exercice (bonhomme noir, muscle travaillé en framboise)

struct ExerciseAnimation: View {
    let ex: String
    var paused = false
    /// Séries automatiques : une répétition dessinée par répétition comptée, à partir de `origin`
    var period: Double? = nil
    var origin: Date? = nil
    static func available(_ ex: String) -> Bool { ["squat", "biceps", "devInc"].contains(ex) || AnimSpec.all[ex] != nil }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: paused)) { tl in
            Canvas { ctx, size in
                let t: Double = {
                    guard let period, let origin, period > 0 else { return tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Pose.cycle) }
                    return max(0, tl.date.timeIntervalSince(origin)).truncatingRemainder(dividingBy: period) * Pose.cycle / period
                }()
                // Cadre 240 × 220, plus une marge en haut pour les bras et les têtes levés
                let h = 220 + AnimEngine.top
                let k = min(size.width / 240, size.height / h)
                ctx.translateBy(x: (size.width - 240 * k) / 2, y: (size.height - h * k) / 2 + AnimEngine.top * k)
                ctx.scaleBy(x: k, y: k)
                Pose.draw(ex, t: t, in: &ctx)
            }
        }
        .accessibilityHidden(true)
    }
}
