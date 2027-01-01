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

/// Face et dos en grand dans une carte ; les jambes seulement si elles travaillent
struct CarteMuscles: View {
    let primary: [String]
    let support: [String]
    private static let jambes: Set<String> = ["fess_max", "fess_moy", "quad", "adducteurs", "ischios", "mollets", "tibial", "peroniers"]
    var body: some View {
        let entier = !Self.jambes.isDisjoint(with: primary + support)
        VStack(spacing: 10) {
            Color.clear.aspectRatio(480 / (entier ? 668 : 384), contentMode: .fit)
                .overlay(alignment: .top) { MuscleBoard(primary: primary, support: support).aspectRatio(480 / 668, contentMode: .fill) }
                .clipped()
                .frame(maxWidth: 308)
            HStack(spacing: 0) {
                Text("Face").frame(maxWidth: .infinity)
                Text("Dos").frame(maxWidth: .infinity)
            }
            .font(.footnote).foregroundStyle(T.sub).accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity).padding(.horizontal, 22).padding(.vertical, 14).card()
    }
}

/// Muscles principaux, en soutien, et ceux des exercices non faits
struct MuscleChips: View {
    let primary: [String]
    let support: [String]
    var missed: [String] = []
    /// Fiche d'un exercice : peu de muscles, à droite de leur titre
    var enLigne = false
    var body: some View {
        let p = Anatomy.families(primary)
        VStack(alignment: .leading, spacing: enLigne ? 12 : 18) {
            groupe(L("Principal"), p, T.accent)
            groupe(L("En soutien"), Anatomy.families(support).filter { !p.contains($0) }, Color(hex: 0xF2A9B8))
            groupe(L("Non fait"), Anatomy.families(missed), Color(hex: 0xBDBDB8), barre: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(18).card()
    }

    @ViewBuilder private func groupe(_ titre: String, _ noms: [String], _ c: Color, barre: Bool = false) -> some View {
        if !noms.isEmpty {
            let t = Text(titre).font(.callout.weight(.bold)).foregroundStyle(T.ink)
            let etiquettes = ForEach(noms, id: \.self) { n in
                HStack(spacing: 7) {
                    Circle().fill(c).frame(width: 10, height: 10)
                    Text(n).strikethrough(barre).lineLimit(1)
                }
                .font(.subheadline.weight(.semibold)).foregroundStyle(barre ? T.sub : T.ink)
                .padding(.horizontal, 14).frame(minHeight: 36).background(Capsule().fill(T.bg))
            }
            let dessous = VStack(alignment: .leading, spacing: 10) { t; FlowLayout(spacing: 8) { etiquettes } }
            if enLigne {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { t; Spacer(minLength: 12); etiquettes }
                    dessous
                }
            } else { dessous }
        }
    }
}

/// Étiquettes qui passent à la ligne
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
                Image("bras").resizable().scaledToFit().frame(width: 20, height: 20).foregroundStyle(T.ink)
                    .frame(width: 36, height: 36).background(Circle().fill(T.line))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(T.ink)
                    Text((Anatomy.families(primary) + (cardio ? [L("Cœur et poumons")] : [])).joined(separator: ", ")).font(.caption).foregroundStyle(T.sub).lineLimit(2)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color(hex: 0xB4B4B9))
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

/// Détail : face et dos, puis les muscles par leur nom
struct MusclesDetailSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let title: String
    let primary: [String]
    let support: [String]
    var missed: [String] = []
    var cardio = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !primary.isEmpty || !support.isEmpty {
                        CarteMuscles(primary: primary, support: support)
                        MuscleChips(primary: primary, support: support, missed: missed)
                    }
                    if cardio { CardioCard() }
                }
                .padding(.horizontal, 20).padding(.vertical, 12)
            }
            .background(T.bg)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .croix { dismiss() }
            .retourGlisse()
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
                        ExerciseAnimation(ex: ex).frame(height: 168).frame(maxWidth: .infinity).padding(14).card()
                    }
                    if Anatomy.cardio([ex]) { CardioCard() } else {
                        CarteMuscles(primary: m.primary, support: m.support)
                        MuscleChips(primary: m.primary, support: m.support, enLigne: true)
                    }
                }
                .padding(.horizontal, 20).padding(.vertical, 12)
            }
            .background(T.bg)
            .navigationTitle(P.name(ex))
            // Nom long : deux lignes plutôt qu'un nom coupé
            .toolbar { ToolbarItem(placement: .principal) { Text(P.name(ex)).font(.headline).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7) } }
            .navigationBarTitleDisplayMode(.inline)
            .croix { dismiss() }
            .retourGlisse()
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
    /// Sans origine donnée : la première répétition part de l'affichage, jamais du milieu
    @State private var affichage = Date()
    @Environment(\.accessibilityReduceMotion) private var reduit
    /// Dessin immobile : photographié par les tests ; pareil avec « Réduire les animations »
    static var figee = false
    static func available(_ ex: String) -> Bool { ["squat", "biceps", "devInc"].contains(ex) || AnimSpec.all[ex] != nil }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: paused || Self.figee || reduit)) { tl in
            Canvas { ctx, size in
                let t: Double = {
                    if Self.figee || reduit { return 0 }
                    guard let period, let origin, period > 0 else { return max(0, tl.date.timeIntervalSince(affichage)).truncatingRemainder(dividingBy: Pose.cycle) }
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
