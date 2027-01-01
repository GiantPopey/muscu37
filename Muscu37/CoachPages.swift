import SwiftUI
import UIKit

extension Step {
    private var texte: String { court ?? label }
    /// « Série 2/4 · 5 rép. » : « 5 rép. » en gros
    var gros: String { reps.map { String(localized: "\($0) rép.") } ?? texte.components(separatedBy: " · ").last ?? texte }
    /// … et « Série 2 sur 4 » dessous
    var rang: String? {
        guard reps == nil, let r = texte.components(separatedBy: " · ").first, r != texte else { return nil }
        return r.replacingOccurrences(of: "/", with: L(" sur "))
    }
}

/// Charges de l'étape du coach
extension CoachEngine {
    var fmt: String {
        let d = P.day(dayId), b = d.blocks(week)
        return blockIndex < b.count ? P.fmt(b[blockIndex], upper: d.upper, week: week) : "37"
    }
    /// Exercice prévu au programme : sa charge y est rangée, même s'il est remplacé
    func prevu(_ s: Step) -> String {
        let d = store.draft(dayId, week), blocks = P.day(dayId).blocks(week)
        return blockIndex < blocks.count ? blocks[blockIndex].ex.first { store.actual($0, d) == s.ex } ?? s.ex : s.ex
    }
    /// Charge de la série : notée pour cette séance, sinon la dernière
    func charge(_ s: Step) -> Double? { s.kg ?? store.charge(prevu(s), fmt, dayId, week).wrappedValue }
    /// L'exercice se charge : ni poids du corps, ni vélo
    func seCharge(_ s: Step) -> Bool { !free && !s.warm && !s.isSegment && !Store.bodyweight.contains(s.ex) }
}

/// Page d'une série, étalonnage et décompte de départ
extension CoachView {
    /// Aperçu simplifié de la page d'arrivée pendant le glissement
    func preview(_ s: Step) -> some View {
        VStack(spacing: 10) {
            Text(s.work ? P.name(s.ex) : s.label).font(.system(size: 34, weight: .heavy)).foregroundStyle(engine.hot ? .white : T.ink)
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6).padding(.horizontal, 40)
            if s.work { Text(s.gros).font(.title2.weight(.bold)).foregroundStyle(engine.hot ? .white : T.sub) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }

    /// `h` : hauteur libre. Le dessin et le grand chiffre rétrécissent sur un petit iPhone ; avec de très grands textes, la page défile.
    func workView(_ s: Step, _ h: CGFloat) -> some View {
        let k = min(1, max(0.5, (h - 250) / 300))
        return ViewThatFits(in: .vertical) {
            serie(s, k)
            ScrollView { serie(s, k) }.scrollIndicators(.hidden)
        }
    }

    private func serie(_ s: Step, _ k: CGFloat) -> some View {
        let auto = engine.autoWork
        return VStack(spacing: 0) {
            // En automatique, le bonhomme, le nom et le grand chiffre mettent en pause et reprennent.
            // Un toucher, pas un bouton : un glissement qui part d'ici change de page
            VStack(spacing: 0) {
                dessin(s).frame(height: (engine.calibWait ? 116 : 176) * k)
                Text(P.name(s.ex)).font(.system(size: 30, weight: .heavy)).foregroundStyle(T.ink).multilineTextAlignment(.center)
                    .lineLimit(2).minimumScaleFactor(0.6).padding(.horizontal, 56)
                if auto, let n = s.reps { compteRebours(s, n, k) } else {
                    HStack(spacing: 12) {
                        Text(s.gros).font(.system(size: engine.calibWait ? 40 : 60 * max(k, 0.7), weight: .heavy)).foregroundStyle(T.ink).lineLimit(1).minimumScaleFactor(0.5)
                        if let c = s.cote { CotePastille(cote: c, taille: 20) }
                    }
                    .padding(.horizontal, 20).padding(.top, 6)
                    if let r = s.rang { Text(r).font(.headline).foregroundStyle(T.sub) }
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { if auto { engine.togglePause() } }
            if !s.warm && !engine.calibWait { repsDots(s).padding(.top, 12) }
            charge(s, auto).padding(.top, 14)
            if engine.calibWait { calibCard }
            // Prévenir de l'exercice qui suit, sans le confondre avec celui-ci : discret, et seulement s'il change
            if let n = nextExercise(after: s), !engine.calibWait {
                (Text("Puis : ") + Text(P.name(n.ex)).bold().foregroundColor(T.ink))
                    .font(.subheadline).foregroundStyle(T.sub).lineLimit(1).minimumScaleFactor(0.7)
                    .padding(.horizontal, 56).padding(.top, auto ? 8 : 20)
                    .accessibilityIdentifier("puis")
            }
        }
        .padding(.top, 4)
    }

    /// Le geste de l'exercice. En pause : estompé sous un rond rouge ; hors série automatique, le toucher ouvre ses muscles
    @ViewBuilder private func dessin(_ s: Step) -> some View {
        let auto = engine.autoWork, pause = auto && engine.isPaused
        let toucher: () -> Void = { if auto { engine.togglePause() } else if Anatomy.known(s.ex) { muscles = s.ex } }
        Group {
            if ExerciseAnimation.available(s.ex) {
                ExerciseAnimation(ex: s.ex, paused: pause, period: engine.animPeriod, origin: engine.animOrigin).opacity(pause ? 0.4 : 1)
            } else {
                // Exercice créé par l'utilisateur : pas de dessin
                Image(systemName: P.icon(s.ex)).font(.system(size: 72)).foregroundStyle(T.ink).frame(maxWidth: .infinity, maxHeight: .infinity).opacity(pause ? 0.4 : 1)
            }
        }
        .overlay {
            if pause {
                Image(systemName: "pause.fill").font(.system(size: 40, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 94, height: 94).background(Circle().fill(T.accent))
                    .shadow(color: T.accent.opacity(0.3), radius: 10, y: 8)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: toucher)
        .accessibilityElement()
        .accessibilityLabel(!auto ? Text("Muscles travaillés") : pause ? Text("Reprendre la série") : Text("Mettre la série en pause"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, toucher)
        .accessibilityIdentifier("animation-serie")
    }

    /// Série automatique : ce qui reste, répétition en cours comprise, comme la voix (3, 2, dernière)
    private func compteRebours(_ s: Step, _ n: Int, _ k: CGFloat) -> some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { tl in
            let reste = max(1, n - engine.repsDone(tl.date))
            VStack(spacing: 0) {
                Text("\(reste)").font(.system(size: 128 * k, weight: .heavy).monospacedDigit()).foregroundStyle(s.cote?.couleur ?? T.ink)
                    .frame(height: 122 * k)
                    .accessibilityLabel(reste == 1 ? L("Dernière !") : String(localized: "Encore \(reste)"))
                    .accessibilityIdentifier("repetitions")
                HStack(spacing: 10) {
                    Text(reste == 1 ? "dernière répétition" : "répétitions restantes").font(.headline).foregroundStyle(T.sub).accessibilityHidden(true)
                    if let c = s.cote { CotePastille(cote: c, taille: 16) }
                }
            }
        }
        .padding(.top, 4)
    }

    /// La charge, à toucher pour l'écrire ; en automatique, le bouton des muscles à côté
    @ViewBuilder private func charge(_ s: Step, _ auto: Bool) -> some View {
        let vide = engine.seCharge(s) && engine.charge(s) == nil, bas = vide && !auto && !engine.calibWait
        VStack(spacing: 8) {
            if bas { Text("Indique la charge que tu utilises").font(.callout.weight(.bold)).foregroundStyle(T.accent) }
            HStack(spacing: 8) {
                if engine.seCharge(s) {
                    ChargeCapsule(x: engine.prevu(s), fmt: engine.fmt, day: engine.dayId, week: engine.week, serree: auto || engine.calibWait, coach: engine, vide: vide)
                }
                if auto && Anatomy.known(s.ex) {
                    Button("Muscles") { muscles = s.ex }
                        .font(.footnote.weight(.bold)).foregroundStyle(T.ink).buttonStyle(Nu())
                        .padding(.horizontal, 12).frame(minHeight: 44).background(Capsule().fill(T.card))
                        .accessibilityLabel("Muscles travaillés").accessibilityIdentifier("muscles-serie")
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            if bas { Text("Touche le chiffre pour l'écrire").font(.subheadline).foregroundStyle(T.sub) }
        }
    }

    /// Exercice jamais chronométré : série d'étalonnage facultative
    private var calibCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Règle ton rythme, une seule fois").font(.title3.weight(.heavy))
            Text("Touche Démarrer, fais tes répétitions à ton rythme, puis touche Fait. Le coach comptera à cette vitesse.")
                .font(.callout).foregroundStyle(Color(hex: 0x3F3F44)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading).card()
        .padding(.horizontal, 20).padding(.top, 20)
    }

    /// Décompte avant la série : le geste à faire, en mouvement, puis le chiffre. Entre la gauche et la droite, le côté qui suit.
    func leadInView(_ l: Date) -> some View {
        GeometryReader { g in
            TimelineView(.periodic(from: .now, by: 0.1)) { tl in
                let left = ExerciseAnimation.figee ? 3 : max(1, Int(l.timeIntervalSince(tl.date).rounded(.up)))
                VStack(spacing: 0) {
                    if let s = engine.step { decompte(s, left, g.size.height) }
                }
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6).padding(.horizontal, 20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(T.bg)
                .contentShape(Rectangle())
                .onTapGesture { engine.skipLead() }
                .accessibilityIdentifier(engine.changement ? "changement-cote" : "decompte-depart")
            }
        }
    }

    @ViewBuilder private func decompte(_ s: Step, _ left: Int, _ h: CGFloat) -> some View {
        let kg = chargeTexte(s)
        if engine.changement, let c = s.cote {
            Text(P.changeDe(s.ex)).font(.system(size: 34, weight: .heavy)).foregroundStyle(T.ink).padding(.top, h * 0.06)
            chiffre(left, h * 0.36, c.couleur).padding(.top, 8)
            CotePastille(cote: c, taille: 34)
            Text("La série repart toute seule.").font(.callout).foregroundStyle(T.sub).padding(.top, 24)
            Spacer(minLength: 8)
            Text(P.name(s.ex) + kg).font(.subheadline.weight(.semibold)).foregroundStyle(T.ink).padding(.bottom, 24)
        } else {
            Text(P.name(s.ex)).font(.system(size: 28, weight: .heavy)).foregroundStyle(T.ink).padding(.top, 6)
            HStack(spacing: 8) {
                Text(s.gros + kg).font(.headline).foregroundStyle(T.sub)
                if let c = s.cote { CotePastille(cote: c, taille: 14) }
            }
            .padding(.top, 2)
            if ExerciseAnimation.available(s.ex) { ExerciseAnimation(ex: s.ex).frame(height: h * 0.33).padding(.top, 8) }
            else { Image(systemName: P.icon(s.ex)).font(.system(size: 72)).foregroundStyle(T.ink).frame(height: h * 0.33) }
            chiffre(left, h * 0.32, T.accent)
            Text("Pose ton téléphone").font(.title2.weight(.heavy)).foregroundStyle(T.ink).padding(.top, 8)
            Text("Touche l'écran pour partir tout de suite.").font(.callout).foregroundStyle(T.sub).padding(.top, 4)
        }
    }
    private func chargeTexte(_ s: Step) -> String {
        guard engine.seCharge(s), let kg = engine.charge(s) else { return "" }
        return " · " + nf(kg) + " kg"
    }
    private func chiffre(_ n: Int, _ t: CGFloat, _ c: Color) -> some View {
        Text("\(n)").font(.system(size: t, weight: .heavy).monospacedDigit()).foregroundStyle(c).frame(height: t)
    }

    /// Prochaine série d'un autre exercice que celui en cours (nil si on enchaîne le même)
    func nextExercise(after s: Step) -> Step? {
        guard engine.at + 1 < engine.steps.count else { return nil }
        let n = engine.steps[(engine.at + 1)...].first { $0.work }
        return n?.ex != s.ex ? n : nil
    }

    /// Pastilles 3-4-5-6-7 du cycle en cours
    @ViewBuilder
    func repsDots(_ s: Step) -> some View {
        if let n = Int(s.label.split(separator: " ").first ?? ""), [3, 4, 5, 6, 7].contains(n), !s.label.contains("/") {
            HStack(spacing: 8) {
                ForEach([3, 4, 5, 6, 7], id: \.self) { r in
                    // Toucher un chiffre : aller à cette série du cycle (refaire une série déjà faite, par exemple)
                    Button {
                        if let i = engine.cycleStep(reps: r) { Haptics.tap(); withAnimation(.snappy) { engine.jump(to: i) } }
                    } label: {
                        Text("\(r)").font(.system(size: 16, weight: .heavy))
                            .frame(width: 42, height: 42)
                            .background(Circle().fill(r < n ? Color(hex: 0xE4E4E0) : .clear))
                            .overlay { if r >= n { Circle().strokeBorder(r == n ? T.accent : Color(hex: 0xCFCFCA), lineWidth: r == n ? 2.5 : 2) } }
                            .foregroundStyle(r == n ? T.accent : T.sub)
                            .frame(width: 46, height: 46)
                            .contentShape(Circle())
                    }
                    .buttonStyle(Nu())   // le rond en cours ne pâlit pas
                    .disabled(r == n)
                    .accessibilityLabel(Text("\(r) répétitions"))
                    .accessibilityHint(r < n ? Text("Refaire cette série") : Text("Aller à cette série"))
                    .accessibilityIdentifier("reps-\(r)")
                }
            }
        }
    }
}
