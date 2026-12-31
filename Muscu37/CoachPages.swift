import SwiftUI
import UIKit

/// Pages du coach : série, repos, étalonnage, décompte
extension CoachView {
    /// « Ensuite : Tirage horizontal », puis la charge à préparer pendant le repos, la série et le côté
    func ensuite(_ n: Step) -> Text {
        let debut = String(localized: "Ensuite : ")
        if n.isSegment { return Text(debut + n.label + " · " + mmss(Double(n.secs))) }
        var t = Text(debut + P.name(n.ex) + "\n")
        if let kg = charge(n), kg > 0 { t = t + Text(nf(kg) + " kg").foregroundColor(T.accent) + Text(" · ") }
        t = t + Text(n.court ?? n.label)
        if let c = n.cote { t = t + Text(" · " + c.nom.lowercased()).foregroundColor(c.couleur) }
        return t
    }

    /// Exercice prévu au programme : sa charge y est rangée, même s'il est remplacé
    func prevu(_ s: Step) -> String {
        let d = store.draft(engine.dayId, engine.week), blocks = P.day(engine.dayId).blocks(engine.week)
        return engine.blockIndex < blocks.count ? blocks[engine.blockIndex].ex.first { store.actual($0, d) == s.ex } ?? s.ex : s.ex
    }
    /// Charge de la série : notée pour cette séance, sinon la dernière
    func charge(_ s: Step) -> Double? { s.kg ?? store.charge(prevu(s), currentFmt(), engine.dayId, engine.week).wrappedValue }

    /// Aperçu simplifié de la page d'arrivée pendant le glissement
    func preview(_ s: Step) -> some View {
        VStack(spacing: 10) {
            Text(s.work ? P.name(s.ex) : s.label).font(T.display(s.work ? 40 : 44))
                .foregroundStyle(s.work ? T.ink : T.accent)
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6).padding(.horizontal, 20)
            if s.work { Text(s.label).font(.system(size: 26, weight: .bold)).foregroundStyle(T.ink) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }

    func workView(_ s: Step) -> some View {
        VStack(spacing: 12) {
            if ExerciseAnimation.available(s.ex) {
                ExerciseAnimation(ex: s.ex, paused: engine.autoWork && engine.isPaused, period: engine.animPeriod, origin: engine.animOrigin)
                    .frame(height: engine.calibWait ? 110 : 170)
                    .opacity(engine.autoWork && engine.isPaused ? 0.35 : 1)
                    // Série automatique : toucher l'animation met en pause ; sinon, les muscles travaillés
                    .onTapGesture { if engine.autoWork && !engine.isPaused { engine.togglePause() } else if !engine.autoWork { muscles = s.ex } }
                    .overlay {
                        if engine.autoWork && engine.isPaused && engine.leadIn == nil {
                            Button { engine.togglePause() } label: {
                                Image(systemName: "pause.fill").font(.system(size: 38, weight: .bold)).foregroundStyle(.white)
                                    .frame(width: 96, height: 96).background(Circle().fill(T.accent))
                                    .shadow(color: T.accent.opacity(0.35), radius: 12, y: 8)
                            }
                            .accessibilityLabel("Reprendre la série")
                            .accessibilityIdentifier("reprendre-serie")
                        }
                    }
                    .accessibilityElement()
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("animation-serie")
            } else {
                Image(systemName: P.icon(s.ex)).font(.system(size: 40)).foregroundStyle(T.accent)
            }
            Text(P.name(s.ex)).font(T.display(40)).multilineTextAlignment(.center)
                .lineLimit(2).minimumScaleFactor(0.6).padding(.horizontal, 20)
            HStack(spacing: 10) {
                Text(s.court ?? s.label).font(.system(size: 30, weight: .bold)).foregroundStyle(T.ink).multilineTextAlignment(.center)
                if let c = s.cote { CotePastille(cote: c, taille: 22) }
            }
            .padding(.horizontal, 16)
            if let kg = s.kg { Text("\(nf(kg)) kg").font(.title2.weight(.semibold).monospacedDigit()).foregroundStyle(T.sub) }
            else if !engine.free && !s.warm && !Store.bodyweight.contains(s.ex) { ChargeCapsule(x: prevu(s), fmt: currentFmt(), day: engine.dayId, week: engine.week, coach: engine) }
            if Anatomy.known(s.ex) {
                Button { muscles = s.ex } label: {
                    Label("Muscles travaillés", systemImage: "figure.arms.open").font(.subheadline.weight(.bold))
                }
                .foregroundStyle(T.accent)
            }
            if !s.warm { repsDots(s) }
            if engine.autoWork, let n = s.reps { repsProgress(n) }
            if engine.calibWait { calibCard(s) }
            // Prévenir de l'exercice qui suit, sans le confondre avec celui-ci : discret, et seulement s'il change
            if let n = nextExercise(after: s) {
                Label {
                    Text("Puis : ") + Text(P.name(n.ex)).bold()
                } icon: { Image(systemName: "arrow.turn.down.right") }
                .font(.footnote).foregroundStyle(T.sub)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Capsule().strokeBorder(Color(hex: 0xD6D6D1), lineWidth: 1))
                .padding(.top, 6)
                .accessibilityIdentifier("puis")
            }
        }
    }

    /// Avancement des répétitions d'une série automatique
    func repsProgress(_ n: Int) -> some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { tl in
            let k = engine.repsDone(tl.date)
            let teinte = engine.step?.cote?.couleur ?? T.accent
            VStack(spacing: 6) {
                ProgressView(value: Double(k), total: Double(n)).tint(teinte).frame(width: 240)
                // Même compte que la voix : ce qu'il reste, répétition en cours comprise
                Text(engine.isPaused ? L("En pause · touche l'icône") : n - k <= 1 ? L("Dernière !") : String(localized: "Encore \(n - k)"))
                    .font(.subheadline.weight(.bold)).foregroundStyle(engine.isPaused ? T.accent : teinte)
                    .accessibilityIdentifier("repetitions")
            }
        }
    }

    /// Exercice jamais chronométré : série d'étalonnage facultative
    func calibCard(_ s: Step) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Série d'étalonnage · facultative").sectionLabel(T.accent)
            (Text("Une seule fois : touche ") + Text("Démarrer").bold() + Text(", fais tes répétitions à ton rythme, puis ") + Text("Fait").bold() + Text(". L'app garde ton rythme pour les autres exercices."))
                .font(.subheadline).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button("Démarrer") { engine.calibStart() }
                    .buttonStyle(PillButton(fill: T.accent, ink: .white))
                    .accessibilityIdentifier("etalonnage-demarrer")
                Button(String(localized: "Passer (auto \(nf(Tempo.secondes(s.ex))) s)")) { engine.calibSkip() }
                    .buttonStyle(PillButton(fill: Color(hex: 0xF1F1EF)))
                    .accessibilityIdentifier("etalonnage-passer")
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(T.card))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(T.accent, lineWidth: 1.5))
        .padding(.horizontal, 22)
    }

    /// Grand décompte avant la série
    func leadInView(_ l: Date) -> some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { tl in
            let left = max(1, Int(l.timeIntervalSince(tl.date).rounded(.up)))
            VStack(spacing: 6) {
                if engine.changement, let s = engine.step, let c = s.cote {
                    // Entre la gauche et la droite : juste le temps de changer de jambe ou de bras
                    Text("\(left)").font(T.display(170)).foregroundStyle(c.couleur).monospacedDigit()
                    CotePastille(cote: c, taille: 40).padding(.bottom, 8)
                    Text(P.changeDe(s.ex)).font(.title3.weight(.heavy))
                    Text("La série repart toute seule.").font(.subheadline).foregroundStyle(T.sub)
                } else {
                    // Seul le dessin reste, estompé : plus de texte derrière le chiffre
                    if let s = engine.step, ExerciseAnimation.available(s.ex) { ExerciseAnimation(ex: s.ex, paused: true).frame(height: 170).opacity(0.16).accessibilityHidden(true) }
                    Text("\(left)").font(T.display(170)).foregroundStyle(T.accent).monospacedDigit()
                    Text("Pose ton téléphone").font(.title3.weight(.heavy))
                    Text("Touche l'écran pour partir tout de suite.").font(.subheadline).foregroundStyle(T.sub)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(T.bg.opacity(engine.changement ? 0.88 : 1))
            .contentShape(Rectangle())
            .onTapGesture { engine.skipLead() }
            .accessibilityIdentifier(engine.changement ? "changement-cote" : "decompte-depart")
        }
    }

    /// Prochaine série d'un autre exercice que celui en cours (nil si on enchaîne le même)
    func nextExercise(after s: Step) -> Step? {
        guard engine.at + 1 < engine.steps.count else { return nil }
        let n = engine.steps[(engine.at + 1)...].first { $0.work }
        return n?.ex != s.ex ? n : nil
    }

    func restView(_ s: Step) -> some View {
        VStack(spacing: 8) {
            // Ce qui se passe maintenant en gros (repos, échauffement) ; la suite en petit, pour ne pas croire que l'exercice dure
            // Fractionné : minute forte en framboise, minute facile en encre, reconnaissables sans lire
            // Minute forte : fond framboise, donc titre et anneau en blanc
            let tint = engine.hot ? Color.white : (s.isSegment && !s.hard ? T.ink : T.accent)
            Text(engine.free ? String(localized: "Minuteur") : s.label).font(T.display(s.isSegment ? 64 : 44))
                .foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 20)
            if let n = engine.nextWork {
                ensuite(n)
                    .font(.subheadline.weight(.bold)).foregroundStyle(engine.hot ? .white : T.ink)
                    .multilineTextAlignment(.center).lineLimit(3).padding(.horizontal, 24)
            }
            TimelineView(.animation(paused: engine.isPaused)) { tl in
                let left = engine.remaining(tl.date)
                // Échauffement : un simple chrono qui monte, sans anneau ni objectif
                let up = engine.inWarmup, shown = engine.chrono(tl.date)
                let frac = left / max(engine.restTotal, 1)
                // Décompte des 5 dernières secondes : le chiffre bat à chaque seconde
                let last = !up && left > 0 && left <= 5
                let beat = last ? 1 + 0.12 * max(0, (left - left.rounded(.down)) * 2 - 1) : 1
                let ring: CGFloat = engine.inWarmup ? 150 : (s.isSegment ? 270 : UIScreen.main.bounds.height < 700 ? 220 : 290)   // petit iPhone : la place du tempo
                ZStack {
                    // Disque blanc en minute forte : le chrono et la cuisse rouge du vélo restent lisibles
                    if engine.hot { Circle().fill(.white).padding(12) }
                    if !up {
                        Circle().stroke(engine.hot ? Color.white.opacity(0.35) : Color(hex: 0xE4E4E0), lineWidth: 9)
                        Circle().trim(from: 0, to: CGFloat(min(max(frac, 0), 1)))
                            .stroke(tint, style: StrokeStyle(lineWidth: last ? 12 : 9, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    VStack(spacing: 6) {
                        // Cardio : l'animation reste visible au centre de l'anneau (une seule page pour tout le vélo)
                        if s.isSegment && ExerciseAnimation.available(s.ex) {
                            ExerciseAnimation(ex: s.ex).frame(height: 118).onTapGesture { muscles = s.ex }
                        }
                        Text(mmss(shown)).font(.system(size: s.isSegment ? 56 : 80, weight: last ? .semibold : .thin).monospacedDigit())
                            .foregroundStyle(last ? T.accent : T.ink)
                            .accessibilityIdentifier("chrono")
                            // Toujours tous les chiffres : jamais « 0:1… », quelle que soit la place proposée
                            .lineLimit(1).fixedSize()
                            .scaleEffect(beat)
                        if up && !engine.isPaused {
                            Text("conseillé : 5 à 10 min").font(.subheadline).foregroundStyle(T.sub)
                        } else if let e = engine.end {
                            Label(e.formatted(date: .omitted, time: .shortened), systemImage: "bell.fill")
                                .font(.subheadline).foregroundStyle(T.sub)
                        } else if engine.isPaused {
                            Text("En pause").font(.subheadline.bold()).foregroundStyle(T.accent)
                        }
                    }
                }
                .frame(width: ring, height: ring)
                .overlay {
                    if reposSimple {
                        Button { Haptics.tap(); engine.togglePause() } label: { Color.clear.contentShape(Circle()) }
                            .buttonStyle(.plain)
                            .accessibilityLabel(engine.isPaused ? Text("Reprendre") : Text("Pause")).accessibilityIdentifier("pause")
                    }
                }
            }
            .padding(.top, 10)
            // Vélo : « Muscles travaillés » comme pour les autres exercices (fiche cœur et poumons)
            if s.isSegment && Anatomy.known(s.ex) {
                Button { muscles = s.ex } label: {
                    Label("Muscles travaillés", systemImage: "heart.fill").font(.subheadline.weight(.bold))
                }
                .foregroundStyle(engine.hot ? .white : T.accent)
                .accessibilityIdentifier("muscles-velo")
            }
            // Échauffement libre : des idées, pas un programme imposé
            if engine.inWarmup && !engine.warmTips.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(engine.warmTips, id: \.self) { t in
                        Label(t, systemImage: "checkmark.circle").font(.subheadline).foregroundStyle(T.ink)
                            // Toujours en entier : les charges sont au bout de la ligne
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(14).frame(maxWidth: .infinity, alignment: .leading).card()
                .padding(.horizontal, 20).padding(.top, 6)
                .accessibilityIdentifier("conseils-echauffement")
            }
        }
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
                        Text("\(r)").font(T.display(20))
                            .frame(width: 42, height: 42)
                            .background(Circle().fill(r < n ? Color(hex: 0xE4E4E0) : (r == n ? T.card : .clear)))
                            .overlay(Circle().strokeBorder(r == n ? T.accent : Color(hex: 0xD6D6D1), lineWidth: 2))
                            .foregroundStyle(r == n ? T.accent : T.sub)
                            .frame(width: 46, height: 46)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(r == n)
                    .accessibilityLabel(Text("\(r) répétitions"))
                    .accessibilityHint(r < n ? Text("Refaire cette série") : Text("Aller à cette série"))
                    .accessibilityIdentifier("reps-\(r)")
                }
            }
            .padding(.top, 8)
        }
    }

    func circleButton(_ t: String, fg: Color, bg: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(fg)
                .frame(width: 84, height: 84)
                .background(Circle().fill(bg))
                .overlay(Circle().strokeBorder(bg, lineWidth: 2).padding(-5))
        }
        .buttonStyle(.plain)
    }

    func currentFmt() -> String {
        let d = P.day(engine.dayId)
        let b = d.blocks(engine.week)
        guard engine.blockIndex < b.count else { return "37" }
        return P.fmt(b[engine.blockIndex], upper: d.upper, week: engine.week)
    }
}

/// Sous le chrono du repos : du temps en plus et, après une série automatique, le rythme de la voix
struct BoutonsRepos: View {
    /// Exercice dont le tempo se corrige ; nil après une série sans compte
    let ex: String?
    @State private var secondes: Double

    init(ex: String?) { self.ex = ex; _secondes = State(initialValue: ex.map { Tempo.secondes($0) } ?? 0) }

    var body: some View {
        HStack(spacing: 8) {
            if let ex { rythme(ex, L("Plus lent"), plusVite: false).accessibilityIdentifier("rythme-lent") }
            Button { Haptics.tap(); CoachEngine.shared.addTime(15) } label: { Text(verbatim: "+15 s").frame(maxWidth: ex == nil ? nil : .infinity) }
            if let ex { rythme(ex, L("Plus vite"), plusVite: true).accessibilityIdentifier("rythme-vite") }
        }
        .buttonStyle(PillButton())
        .padding(.horizontal, 20).padding(.bottom, 16)
    }

    private func rythme(_ ex: String, _ nom: String, plusVite: Bool) -> some View {
        Button {
            Haptics.tap()
            Tempo.corriger(ex, plusVite: plusVite)
            secondes = Tempo.secondes(ex)
        } label: { Text(nom).frame(maxWidth: .infinity) }
        // Le chiffre n'est plus à l'écran, VoiceOver le dit encore
        .accessibilityValue(P.name(ex) + ", " + String(localized: "\(nf((secondes * 10).rounded() / 10)) s par rép."))
    }
}
