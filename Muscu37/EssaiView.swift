import SwiftUI

/// Écrans de l'essai guidé (sauf « Aujourd'hui », qui est le vrai). Tout reste dans cette vue et disparaît avec elle.
struct EssaiView: View {
    let phase: Essai.Phase
    /// Lancer la vraie séance du jour
    let vraie: () -> Void
    @State private var kg = 20.0
    @State private var kgSuivant = 7.5
    @State private var feel: Int?
    @State private var fin = Date()
    private static let repos = 10.0, pause = 15.0
    private let ex = "devInc", suivant = "poulPecs"

    var body: some View {
        page
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .top, spacing: 0) {
                if phase != .proposition && phase != .bilan { BandeauEssai().padding(.horizontal, 16).padding(.bottom, 6) }
            }
            .background((phase == .suivante || phase == .fin ? T.accent : T.bg).ignoresSafeArea())
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityAddTraits(.isModal)
            .task(id: phase) { await minuter() }
            .onDisappear { SoundKit.shared.cancelCountdown() }
    }

    @ViewBuilder private var page: some View {
        switch phase {
        case .proposition: proposition
        case .accueil: EmptyView()
        case .serie: serie(1)
        case .repos: reposPage
        case .derniere: serie(2)
        case .ressenti: ressenti
        case .suivante: suivante
        case .fin: FinSeanceView(bilan: Self.bilan) { Essai.shared.suite() }
        case .bilan: conclusion
        }
    }

    /// Repos et étape suivante : le décompte finit tout seul, avec le vrai son
    private func minuter() async {
        SoundKit.shared.cancelCountdown()
        guard phase == .repos || phase == .suivante else { return }
        let duree = phase == .repos ? Self.repos : Self.pause
        fin = Date().addingTimeInterval(duree)
        guard !ExerciseAnimation.figee else { return }
        try? await Task.sleep(for: .seconds(duree - 6))
        guard !Task.isCancelled else { return }
        SoundKit.shared.countdown(endingAt: fin)
        try? await Task.sleep(for: .seconds(max(0, fin.timeIntervalSinceNow)))
        guard !Task.isCancelled else { return }
        Haptics.alert(sound: false)
        Essai.shared.suite()
    }

    /// 40 XP pour de faux, sur un niveau vierge
    static var bilan: BilanXP {
        let a = Progression()
        var p = a
        p.xp = Rewards.stepXP + Rewards.perfectStepXP
        return BilanXP(id: "essai", titre: P.day("lun").titleL, lignes: [.init(nom: L("1 étape"), xp: Rewards.stepXP), .init(nom: L("1 étape toute réussie"), xp: Rewards.perfectStepXP)],
                       avant: a, apres: p, flamme: 2, flammeAvant: 1)
    }

    // MARK: Écrans

    private var proposition: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)
            ExerciseAnimation(ex: ex).frame(maxHeight: 170).accessibilityHidden(true)
            Text("Fais ta première séance pour de faux").font(.largeTitle.weight(.heavy)).foregroundStyle(T.ink).padding(.top, 16).padding(.horizontal, 24)
                .accessibilityIdentifier("essai-titre")
            Text("2 minutes, sans machine ni poids.").font(.body).foregroundStyle(T.sub).padding(.top, 8)
            VStack(spacing: 0) {
                ligne("play.fill", L("Une vraie séance, en court"), L("Le coach, le repos, ton ressenti"))
                ligne("xmark", L("Rien n'est enregistré"), L("Ni séance, ni charge, ni XP"))
                ligne("arrow.right", L("Tu peux passer à tout moment"), L("Il reste dans Réglages › Aide"))
            }
            .padding(.horizontal, 18).padding(.vertical, 8).card().padding(.horizontal, 20).padding(.top, 20)
            Spacer(minLength: 12)
            Button("Commencer l'essai") { Essai.shared.suite() }.buttonStyle(PrimaryButton(color: T.accent)).padding(.horizontal, 20).accessibilityIdentifier("essai-commencer")
            Button("Passer") { Essai.shared.aller(nil) }.font(.headline).foregroundStyle(T.sub).frame(minHeight: 50).accessibilityIdentifier("essai-refuser")
        }
        .multilineTextAlignment(.center)
    }

    private func ligne(_ icone: String, _ titre: String, _ detail: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icone).font(.footnote.weight(.heavy)).foregroundStyle(T.accent).frame(width: 32, height: 32).background(Circle().fill(T.accentSoft))
            VStack(alignment: .leading, spacing: 1) {
                Text(titre).font(.callout.weight(.semibold)).foregroundStyle(T.ink)
                Text(detail).font(.footnote).foregroundStyle(T.sub)
            }
            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.leading).padding(.vertical, 9).accessibilityElement(children: .combine)
    }

    private func entete(_ faites: Int) -> some View {
        VStack(spacing: 12) {
            Text("\(faites)/\(2) séries").font(.subheadline.weight(.heavy)).foregroundStyle(T.ink)
            HStack(spacing: 5) {
                ForEach(0..<2, id: \.self) { i in
                    Capsule().fill(i < faites ? T.ink : i == faites ? T.accent : T.line).frame(height: 7)
                }
            }
        }
        .padding(.horizontal, 16).padding(.top, 10)
    }

    private func serie(_ n: Int) -> some View {
        VStack(spacing: 12) {
            entete(n - 1)
            Spacer(minLength: 0)
            ExerciseAnimation(ex: ex).frame(maxHeight: 150).accessibilityHidden(true)
            Text(P.name(ex)).font(T.display(36)).foregroundStyle(T.ink).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6).padding(.horizontal, 20)
            Text("Série \(n)/\(2) · \("5") rép.").font(.title2.weight(.bold)).foregroundStyle(T.ink).accessibilityIdentifier("essai-serie-\(n)")
            charge($kg, 2, fond: T.card)
            Spacer(minLength: 0)
            if n == 1 {
                BulleEssai(titre: L("Fais ta série, puis touche « Fait »"), texte: L("Ici, mime le geste. En vrai, règle ta charge avec − et +.")).padding(.horizontal, 16)
            }
            Button("Fait") { Haptics.tap(); Essai.shared.suite() }.buttonStyle(PrimaryButton(color: T.accent)).padding(.horizontal, 20).padding(.bottom, 12)
                .accessibilityIdentifier("essai-fait")
        }
    }

    private var reposPage: some View {
        VStack(spacing: 10) {
            entete(1)
            Text("Repos").font(T.display(40)).foregroundStyle(T.accent).padding(.top, 8)
            Text("Ensuite : \(P.name(ex))").font(.subheadline.weight(.bold)).foregroundStyle(T.ink).multilineTextAlignment(.center).padding(.horizontal, 24)
            TimelineView(.animation(paused: ExerciseAnimation.figee)) { tl in
                let r = ExerciseAnimation.figee ? Self.repos * 0.8 : max(0, fin.timeIntervalSince(tl.date))
                ZStack {
                    Circle().stroke(T.line, lineWidth: 9)
                    Circle().trim(from: 0, to: min(1, r / Self.repos)).stroke(T.accent, style: StrokeStyle(lineWidth: 9, lineCap: .round)).rotationEffect(.degrees(-90))
                    Text(mmss(r.rounded(.up))).font(.system(size: 76, weight: r <= 5 ? .semibold : .thin).monospacedDigit()).foregroundStyle(r <= 5 ? T.accent : T.ink)
                }
            }
            .frame(maxWidth: 280, maxHeight: 280).padding(.vertical, 6).accessibilityIdentifier("essai-repos")
            Spacer(minLength: 0)
            BulleEssai(titre: L("Le repos part tout seul"), texte: L("Ton iPhone sonne à la fin. Ici, 10 secondes suffisent.")).padding(.horizontal, 16)
            Button("Passer le repos") { Haptics.tap(); Essai.shared.suite() }.buttonStyle(PrimaryButton(color: T.ink)).padding(.horizontal, 20).padding(.bottom, 12)
                .accessibilityIdentifier("essai-passer-repos")
        }
    }

    private var ressenti: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Étape \(1) terminée").sectionLabel(T.sub).padding(.top, 14)
            Text("Comment c'était ?").font(.largeTitle.weight(.heavy)).foregroundStyle(T.ink)
            Text("Pense à la dernière série, la plus dure.").font(.subheadline).foregroundStyle(T.sub)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(P.name(ex)).font(.headline).foregroundStyle(T.ink)
                    Spacer()
                    Text("\(nf(kg)) kg").font(.subheadline).foregroundStyle(T.sub)
                }
                FeelChips(feel: $feel, ex: "essai")
            }
            .padding(14).card()
            BulleEssai(titre: L("Dis comment c'était"), texte: L("L'app s'en sert pour te conseiller la bonne charge la prochaine fois."))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .task(id: feel) {
            guard feel != nil else { return }
            try? await Task.sleep(for: .seconds(0.6))
            if !Task.isCancelled { Essai.shared.suite() }
        }
    }

    private var suivante: some View {
        ZStack {
            FondLiquide(reste: { ExerciseAnimation.figee ? Self.pause * 0.85 : max(0, fin.timeIntervalSince($0)) }, total: Self.pause) { n, encre, _ in
                VStack(spacing: 0) {
                    Text("Étape suivante").font(T.display(42)).foregroundStyle(encre).lineLimit(1).minimumScaleFactor(0.6)
                    Text(mmss(Double(n))).font(.system(size: 130, weight: .heavy).monospacedDigit()).foregroundStyle(encre).lineLimit(1).minimumScaleFactor(0.5)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity).padding(.horizontal, 16).padding(.top, 8)
            }
            VStack(spacing: 14) {
                Spacer(minLength: 210)
                BulleEssai(titre: L("Prépare la suite pendant le repos"), texte: L("Va à la machine et règle ta charge ici."))
                Spacer(minLength: 0)
                HStack(spacing: 12) {
                    ExerciseAnimation(ex: suivant).frame(width: 92, height: 88).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(P.name(suivant)).font(.callout.weight(.heavy)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.7)
                        charge($kgSuivant, 2.5, fond: T.bg)
                    }
                    Spacer(minLength: 0)
                }
                .padding(12).card()
                Button("Terminer l'essai") { Haptics.tap(); Essai.shared.suite() }.font(.headline.weight(.heavy)).foregroundStyle(T.accent)
                    .frame(maxWidth: .infinity, minHeight: 54).background(Capsule().fill(T.card)).padding(.bottom, 12).accessibilityIdentifier("essai-terminer")
            }
            .padding(.horizontal, 16)
        }
    }

    private var conclusion: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)
            Image(systemName: "checkmark").font(.system(size: 42, weight: .heavy)).foregroundStyle(.white).frame(width: 96, height: 96).background(Circle().fill(T.ok))
            Text("C'est tout !").font(.largeTitle.weight(.heavy)).foregroundStyle(T.ink).padding(.top, 22).accessibilityIdentifier("essai-bilan")
            Text("L'essai est effacé : tes charges et tes XP n'ont pas bougé.").font(.body).foregroundStyle(T.sub).padding(.top, 8).padding(.horizontal, 32)
            VStack(spacing: 0) {
                ligne("flame.fill", L("Garde ta flamme allumée"), L("2 séances en 7 jours suffisent"))
                ligne("arrow.counterclockwise", L("À refaire quand tu veux"), L("Réglages › Aide › Essai guidé"))
            }
            .padding(.horizontal, 18).padding(.vertical, 8).card().padding(.horizontal, 20).padding(.top, 24)
            Spacer(minLength: 12)
            Button("Lancer une vraie séance") { Essai.shared.aller(nil); vraie() }.buttonStyle(PrimaryButton(color: T.accent)).padding(.horizontal, 20).accessibilityIdentifier("essai-vraie")
            Button("Continuer à explorer") { Essai.shared.aller(nil) }.buttonStyle(SecondaryButton()).padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 12)
                .accessibilityIdentifier("essai-explorer")
        }
        .multilineTextAlignment(.center)
    }

    /// Une charge pour de faux : même geste que dans le coach, rien n'est noté
    private func charge(_ v: Binding<Double>, _ cran: Double, fond: Color) -> some View {
        HStack(spacing: 0) {
            bouton("minus", L("Diminuer la charge")) { v.wrappedValue = max(cran, v.wrappedValue - cran) }
            Text("\(nf(v.wrappedValue)) kg").font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(T.ink).frame(minWidth: 84)
            bouton("plus", L("Augmenter la charge")) { v.wrappedValue += cran }
        }
        .background(Capsule().fill(fond))
    }

    private func bouton(_ icone: String, _ nom: String, _ action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); action() } label: {
            Image(systemName: icone).font(.headline.bold()).foregroundStyle(T.accent).frame(width: 46, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(nom)
    }
}
