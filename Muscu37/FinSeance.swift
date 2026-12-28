import SwiftUI

/// Ce que la séance rapporte, et où elle mène
struct BilanXP: Identifiable, Equatable {
    struct Ligne: Equatable { let nom: String, xp: Int }
    let id: String
    let titre: String
    let lignes: [Ligne]
    let gain: Int
    /// Part du niveau déjà remplie avant la séance, puis après (1 : niveau suivant atteint)
    let avant: Double, apres: Double
    /// Niveau visé : celui de la ligne en haut de l'écran
    let vise: Int
    let coutNiveau: Int
    let resteXP: Int
    /// Jours de flamme, nil si la flamme n'a pas grandi
    let flamme: Int?
    /// Jours de flamme juste avant la séance
    let flammeAvant: Int
    /// Niveau pas encore fêté : son écran prend la suite
    let fete: Bool
    var niveauAtteint: Bool { apres >= 1 }

    init(id: String, titre: String, lignes: [Ligne], avant a: Progression, apres p: Progression, flamme: Int?, flammeAvant: Int? = nil, fete: Bool = false) {
        self.id = id; self.titre = titre; self.lignes = lignes; self.flamme = flamme; self.fete = fete
        self.flammeAvant = flammeAvant ?? max(0, (flamme ?? 1) - 1)
        gain = p.xp - a.xp
        avant = min(1, max(0, a.levelProgress))
        apres = p.level > a.level ? 1 : min(1, max(0, p.levelProgress))
        vise = a.level + 1
        coutNiveau = a.levelEnd - a.levelStart
        resteXP = max(0, a.levelEnd - p.xp)
    }
}

extension Store {
    /// Bilan de la séance qui vient d'être enregistrée ; nil si elle ne rapporte rien (le résumé dit pourquoi)
    func bilan(_ l: LogItem) -> BilanXP? {
        let autres = data.logs.filter { $0.id != l.id }
        let a = Rewards.compute(autres, glaconsAchetes: data.achatsGlacons.count), p = progression
        guard p.xp > a.xp else { return nil }
        let d = p.detail[l.id] ?? GainSeance()
        var lignes: [BilanXP.Ligne] = []
        if d.etapes > 0 { lignes.append(.init(nom: d.etapes == 1 ? L("1 étape") : String(localized: "\(d.etapes) étapes"), xp: d.etapes * Rewards.stepXP)) }
        if d.reussies > 0 { lignes.append(.init(nom: d.reussies == 1 ? L("1 étape toute réussie") : String(localized: "\(d.reussies) étapes toutes réussies"), xp: d.reussies * Rewards.perfectStepXP)) }
        if d.records > 0 { lignes.append(.init(nom: d.records == 1 ? L("1 record") : String(localized: "\(d.records) records"), xp: d.records * Rewards.recordXP)) }
        // Le reste vient de la semaine : bonus de 3 ou 4 séances, ou plafond atteint
        let semaine = p.xp - a.xp - lignes.reduce(0) { $0 + $1.xp }
        if semaine != 0 { lignes.append(.init(nom: semaine > 0 ? L("Bonus de la semaine") : L("Plafond de la semaine"), xp: semaine)) }
        let jours = serieAvant(l).jours
        return BilanXP(id: l.id, titre: P.day(l.day).titleL, lignes: lignes, avant: a, apres: p, flamme: serie.jours > jours ? serie.jours : nil, flammeAvant: jours, fete: p.level > data.seenLevel)
    }
}

/// Fin de séance : le liquide monte avec les XP, jusqu'à la ligne du niveau suivant
struct FinSeanceView: View {
    let bilan: BilanXP
    let fini: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var debut = Date()
    /// Hauteur de la ligne du niveau suivant, sous la barre d'état
    private static let ligne: CGFloat = 44

    private var fixe: Bool { ExerciseAnimation.figee || reduceMotion || !Prefs.rewardAnim }
    /// Un paquet d'XP par ligne, l'un après l'autre
    private static let paquet = 1.05
    private var duree: Double { 0.5 + Double(bilan.lignes.count) * Self.paquet }

    /// XP déjà comptés à l'instant `t`
    static func compte(_ lignes: [BilanXP.Ligne], _ t: Double) -> Double {
        lignes.enumerated().reduce(0) { s, l in
            let k = min(1, max(0, (t - 0.5 - Double(l.offset) * paquet) / 0.85))
            return s + Double(l.element.xp) * (1 - pow(1 - k, 3))
        }
    }

    var body: some View {
        GeometryReader { g in
            let marges = g.safeAreaInsets, h = g.size.height + marges.top + marges.bottom
            TimelineView(.animation(minimumInterval: 1 / 60, paused: fixe)) { tl in
                let t = fixe ? 99 : tl.date.timeIntervalSince(debut)
                let xp = Self.compte(bilan.lignes, t)
                let part = bilan.gain > 0 ? min(1, max(0, xp / Double(bilan.gain))) : 1
                let p = bilan.avant + (bilan.apres - bilan.avant) * part
                let haut = marges.top + Self.ligne, k = t - duree
                NiveauLiquide(niveau: h - (h - haut) * p, t: fixe ? 0 : tl.date.timeIntervalSinceReferenceDate, force: fixe ? 0 : 0.45) { encre in
                    textes(xp: Int(xp.rounded()), t: t, encre: encre).padding(.top, marges.top).padding(.bottom, marges.bottom + 88)
                }
                .overlay { choc(k, g.size.width, marges: marges, hauteur: h) }
                .offset(y: BarreChargee.secousse(k, barre: bilan.flamme != nil))
            }
            .ignoresSafeArea()
        }
        .overlay(alignment: .bottom) {
            Button("Continuer", action: fini).buttonStyle(PrimaryButton(color: T.ink))
                .padding(.horizontal, 22).padding(.bottom, 12).accessibilityIdentifier("fin-seance-continuer")
        }
        .background(T.bg.ignoresSafeArea())
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityAddTraits(.isModal)
        .onDisappear { SoundKit.shared.finCoupee() }
        .task {
            debut = Date()
            Haptics.success()
            guard !fixe else { return }
            SoundKit.shared.finDeSeance(lignes: bilan.lignes.count, paquet: Self.paquet, barre: bilan.flamme != nil)
            for _ in bilan.lignes {
                try? await Task.sleep(for: .seconds(Self.paquet))
                guard !Task.isCancelled else { return }
                Haptics.tap()
            }
            // Les vibrations suivent les chocs : le total, les disques, la chute de la barre
            let chocs = bilan.flamme == nil ? [0, Self.sansBarre + 0.16] : [0] + BarreChargee.disques + [BarreChargee.chute]
            for (i, c) in chocs.enumerated() {
                let attente = debut.addingTimeInterval(duree + c).timeIntervalSinceNow
                if attente > 0 { try? await Task.sleep(for: .seconds(attente)) }
                guard !Task.isCancelled else { return }
                if i == 0 || i == chocs.count - 1 { Haptics.success() } else { Haptics.cran(true) }
            }
            try? await Task.sleep(for: .seconds(0.9))
            // Le liquide a atteint la ligne : le niveau suivant prend la suite tout seul
            if !Task.isCancelled, bilan.niveauAtteint, bilan.fete { fini() }
        }
    }

    /// Le total gonfle d'un coup
    private func gonfle(_ k: Double) -> CGFloat { k < 0 ? 1 : CGFloat(1 + 0.34 * exp(-6 * k) * cos(9 * k)) }

    /// Sans flamme gagnée : pas de barre, le reste des XP claque plus tôt
    private static let sansBarre = 0.45

    /// Total atteint : éclair, onde de choc, puis la barre
    private func choc(_ k: Double, _ largeur: CGFloat, marges: EdgeInsets, hauteur h: CGFloat) -> some View {
        Canvas { ctx, s in
            guard k >= 0 else { return }
            if k < 0.18 { ctx.fill(Path(CGRect(origin: .zero, size: s)), with: .color(.white.opacity(0.55 * (1 - k / 0.18)))) }
            BarreChargee.onde(ctx, k, CGPoint(x: s.width / 2, y: marges.top + 210), 300)
            guard let jours = bilan.flamme else { return }
            var g = ctx
            // Barre au-dessus de la dernière ligne ; plus petite si l'écran est court
            let e = min(1, max(0.6, (h - 430) / 420))
            g.translateBy(x: s.width / 2 * (1 - e), y: h - marges.bottom - 132 - 175 * e)
            BarreChargee.dessiner(g, largeur: s.width * e, t: k, jours: jours, avant: bilan.flammeAvant)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func textes(xp: Int, t: Double, encre: Color) -> some View {
        let fin = t >= duree
        return VStack(spacing: 0) {
            HStack {
                if bilan.vise <= 100 { Text("Niveau \(bilan.vise)") }
                Spacer()
                if bilan.vise <= 100, !bilan.niveauAtteint || !fin { Text("\(max(bilan.resteXP, bilan.resteXP + bilan.gain - xp)) XP").monospacedDigit() }
            }
            .font(.footnote.weight(.bold)).foregroundStyle(encre)
            .frame(height: Self.ligne - 8, alignment: .bottom).padding(.bottom, 6)
            Tirets().stroke(encre, style: StrokeStyle(lineWidth: 2, dash: [7, 6])).frame(height: 2)
            Text(bilan.titre).font(.subheadline.weight(.semibold)).foregroundStyle(encre).opacity(0.8).padding(.top, 26)
            Text("Séance terminée").font(.title.weight(.heavy)).foregroundStyle(encre).accessibilityIdentifier("fin-seance")
            Spacer(minLength: 8).frame(maxHeight: 44)
            Text("+\(xp)").font(.system(size: 104, weight: .heavy)).monospacedDigit().tracking(-4).foregroundStyle(encre)
                .lineLimit(1).minimumScaleFactor(0.5).scaleEffect(gonfle(t - duree)).accessibilityIdentifier("fin-seance-xp")
            Text("XP").font(.title3.weight(.heavy)).foregroundStyle(encre)
            Spacer(minLength: 8).frame(maxHeight: 40)
            VStack(spacing: 12) {
                ForEach(Array(bilan.lignes.enumerated()), id: \.offset) { i, l in
                    let vue = min(1, max(0, (t - 0.35 - Double(i) * Self.paquet) / 0.3))
                    HStack { Text(l.nom); Spacer(); Text(l.xp > 0 ? "+\(l.xp)" : "\(l.xp)").fontWeight(.bold).monospacedDigit() }
                        .foregroundStyle(encre).opacity(vue).offset(y: 8 * (1 - vue))
                }
            }
            .font(.headline.weight(.semibold)).frame(width: 290)
            Spacer(minLength: 8)
            let k = t - duree, claque = bilan.flamme == nil ? Self.sansBarre : BarreChargee.chute
            if let f = bilan.flamme {
                // La flamme est dessinée sur la barre ; ici, pour VoiceOver
                Color.clear.frame(height: 1).accessibilityElement()
                    .accessibilityLabel(f == 1 ? L("Flamme de 1 jour") : String(localized: "Flamme de \(f) jours"))
            }
            if !bilan.niveauAtteint, bilan.vise <= 100 {
                Text("Encore \(bilan.resteXP) XP pour le niveau \(bilan.vise)").font(.system(size: 21, weight: .heavy)).foregroundStyle(encre)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .scaleEffect(BarreChargee.claque(k - claque)).opacity(min(1, max(0, (k - claque) / 0.08)))
                    .accessibilityIdentifier("fin-seance-reste")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, 22)
    }
}

/// Ligne horizontale en tirets
private struct Tirets: Shape {
    func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: r.minX, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } }
}
